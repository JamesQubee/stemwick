// Stands in for Stripe Billing in tests and without a key: a calendar, a saved card, bills, and the
// same webhooks in the same shape.
import { notifyBilling, simulatedFacts } from "../providers/stripe-simulated.ts";
import { type Deliver, SimBank, simId } from "../simulators/store.ts";
import type { Db } from "../db.ts";
import { type Billing, billOf, type PlanRow, type PlanStatus } from "./types.ts";

type SimSubscription = {
  ref: string;
  amount: number;
  currency: string;
  every_weeks: number;
  status: PlanStatus;
  clock_at: Date;
  period_end: Date;
  skip_next: boolean;
  card: "good" | "declining";
  open_bill: string | null;
};
type SimBill = { id: string; subscription: string; first: boolean; amount: number; paid: boolean; attempts: number; at: Date; currency: string };

const week = 7 * 86_400_000;
const unix = (d: Date) => Math.floor(d.getTime() / 1000);

export function simulatedBilling(bank: SimBank, deliver: Deliver): Billing & { activate(ref: string): Promise<void> } {
  const { sql } = bank;
  const get = async (ref: string): Promise<SimSubscription> => {
    const [row] = await sql<SimSubscription[]>`select * from sim_subscriptions where ref = ${ref}`;
    if (!row) throw new Error("no such subscription");
    return row;
  };
  const invoiceOf = (b: SimBill) => ({
    object: "invoice",
    id: b.id,
    billing_reason: b.first ? "subscription_create" : "subscription_cycle",
    parent: { subscription_details: { subscription: b.subscription } },
    amount_due: b.amount,
    amount_paid: b.paid ? b.amount : 0,
    currency: b.currency.toLowerCase(),
    attempt_count: b.attempts,
    period_start: unix(b.at),
    created: unix(b.at),
  });
  const write = async (tx: Db, s: SimSubscription, first: boolean, paid: boolean): Promise<SimBill> => {
    const [row] = await tx<SimBill[]>`
      insert into sim_bills (id, subscription, first, amount, paid, attempts, at)
      values (${simId("in_sim_")}, ${s.ref}, ${first}, ${s.amount}, ${paid}, 1, ${s.clock_at}) returning *, ${s.currency}::text as currency`;
    return row!;
  };
  const notify = (b: SimBill) => notifyBilling(deliver, b.paid ? "invoice.paid" : "invoice.payment_failed", invoiceOf(b));

  return {
    async open(plan, payment, _order, key) {
      const ref = `sub_sim_${plan.id.replaceAll("-", "")}`;
      const now = new Date();
      await sql`
        insert into sim_subscriptions (ref, amount, currency, every_weeks, clock_at, period_end)
        values (${ref}, ${plan.amount}, ${plan.currency}, ${plan.every_weeks}, ${now}, ${new Date(now.getTime() + plan.every_weeks * week)})
        on conflict (ref) do nothing`;
      const p = await bank.open({
        ref: simId("pi_sim_"),
        provider: "stripe",
        key,
        amount: payment.amount,
        currency: payment.currency,
        meta: { payment_id: payment.id, subscription: ref },
      });
      return { ref: p.ref, subscription: ref, clock: ref, action: { type: "sim_card", ref: p.ref }, facts: simulatedFacts(p) };
    },

    /** The first bill was paid in the checkout. */
    async activate(ref) {
      const made = await sql.begin(async (tx) => {
        const [s] = await tx<SimSubscription[]>`
          update sim_subscriptions set status = 'active' where ref = ${ref} and status = 'incomplete' returning *`;
        return s ? write(tx, s, true, true) : null;
      });
      if (made) await notify(made as SimBill);
    },

    async state(plan) {
      const s = await get(plan.provider_ref!);
      return {
        status: s.status,
        periodEnd: s.period_end,
        clockAt: s.clock_at,
        skipNext: s.skip_next,
        cardLabel: s.status === "incomplete" ? null : s.card === "good" ? "visa 4242" : "visa 0341",
      };
    },

    async change(plan, action) {
      const ref = plan.provider_ref!;
      if (action === "skip") {
        await sql`
          update sim_subscriptions set skip_next = true, period_end = period_end + make_interval(weeks => every_weeks)
          where ref = ${ref} and not skip_next`;
      } else {
        const status = { pause: "paused", resume: "active", cancel: "canceled" }[action];
        await sql`update sim_subscriptions set status = ${status} where ref = ${ref} and status <> 'canceled'`;
      }
    },

    async moveClock(plan, to) {
      const made = await sql.begin(async (tx) => {
        // Locked, so that two presses at once cannot charge the same week twice.
        const [s] = await tx<SimSubscription[]>`select * from sim_subscriptions where ref = ${plan.provider_ref!} for update`;
        if (!s || s.clock_at >= to) return null;
        const due = s.period_end <= to;
        const charged = due && s.status === "active";
        const paid = charged && s.card === "good";
        const [after] = await tx<SimSubscription[]>`
          update sim_subscriptions set clock_at = ${to},
            skip_next = ${due ? false : s.skip_next},
            period_end = ${due ? new Date(s.period_end.getTime() + s.every_weeks * week) : s.period_end},
            status = ${charged && !paid ? "past_due" : s.status}
          where ref = ${s.ref} returning *`;
        if (!charged) return null;
        const bill = await write(tx, after!, false, paid);
        if (!paid) await tx`update sim_subscriptions set open_bill = ${bill.id} where ref = ${s.ref}`;
        return bill;
      });
      if (made) await notify(made as SimBill);
    },

    clockBusy: async () => false,

    async useCard(plan, card) {
      await sql`update sim_subscriptions set card = ${card} where ref = ${plan.provider_ref!}`;
    },

    async overdue(plan) {
      const s = await get(plan.provider_ref!);
      return s.open_bill ? { bill: s.open_bill, amount: s.amount, clientSecret: null } : null;
    },

    async payOverdue(plan: PlanRow) {
      const made = await sql.begin(async (tx) => {
        const [s] = await tx<SimSubscription[]>`
          select * from sim_subscriptions where ref = ${plan.provider_ref!} and status = 'past_due' for update`;
        if (!s?.open_bill) return null;
        const paid = s.card === "good";
        const [bill] = await tx<SimBill[]>`
          update sim_bills set paid = ${paid}, attempts = attempts + 1 where id = ${s.open_bill} returning *, ${s.currency}::text as currency`;
        if (paid) await tx`update sim_subscriptions set status = 'active', open_bill = null where ref = ${s.ref}`;
        return bill!;
      });
      if (made) await notify(made as SimBill);
    },

    async bills(plan) {
      const rows = await sql<SimBill[]>`
        select b.*, s.currency from sim_bills b join sim_subscriptions s on s.ref = b.subscription
        where b.subscription = ${plan.provider_ref!} order by b.at desc limit 12`;
      return rows.map((b) => billOf(invoiceOf(b))!);
    },

    async renewalsPaid(plan) {
      const [row] = await sql<{ total: number }[]>`
        select coalesce(sum(amount), 0)::bigint as total from sim_bills where subscription = ${plan.provider_ref!} and paid and not first`;
      return row!.total;
    },
  };
}
