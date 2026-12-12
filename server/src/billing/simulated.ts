// Stands in for Stripe Billing in tests and without a key: a calendar, a saved card, bills, and the
// same webhooks in the same shape.
import { notifyBilling, simulatedFacts } from "../providers/stripe-simulated.ts";
import { type Deliver, SimBank, simId } from "../simulators/store.ts";
import type { Billing, PlanRow, PlanStatus } from "./types.ts";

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
  attempts: number;
};

const week = 7 * 86_400_000;
const unix = (d: Date) => Math.floor(d.getTime() / 1000);

export function simulatedBilling(bank: SimBank, deliver: Deliver): Billing & { activate(ref: string): Promise<void> } {
  const { sql } = bank;
  const get = async (ref: string): Promise<SimSubscription> => {
    const [row] = await sql<SimSubscription[]>`select * from sim_subscriptions where ref = ${ref}`;
    if (!row) throw new Error("no such subscription");
    return row;
  };
  const bill = (s: SimSubscription, type: "invoice.paid" | "invoice.payment_failed", id: string, first: boolean) =>
    notifyBilling(deliver, type, {
      object: "invoice",
      id,
      billing_reason: first ? "subscription_create" : "subscription_cycle",
      parent: { subscription_details: { subscription: s.ref } },
      amount_due: s.amount,
      amount_paid: type === "invoice.paid" ? s.amount : 0,
      currency: s.currency.toLowerCase(),
      attempt_count: s.attempts,
      period_start: unix(s.clock_at),
      created: unix(s.clock_at),
    });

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
      const [s] = await sql<SimSubscription[]>`
        update sim_subscriptions set status = 'active', attempts = 1 where ref = ${ref} and status = 'incomplete' returning *`;
      if (s) await bill(s, "invoice.paid", simId("in_sim_"), true);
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
        const s = await get(ref);
        await sql`update sim_subscriptions set skip_next = true, period_end = ${new Date(s.period_end.getTime() + s.every_weeks * week)} where ref = ${ref}`;
      } else {
        const status = { pause: "paused", resume: "active", cancel: "canceled" }[action];
        await sql`update sim_subscriptions set status = ${status} where ref = ${ref}`;
      }
    },

    async moveClock(plan, to) {
      const before = await get(plan.provider_ref!);
      const due = before.period_end <= to;
      const [s] = await sql<SimSubscription[]>`
        update sim_subscriptions set clock_at = ${to},
          skip_next = ${due ? false : before.skip_next}, attempts = ${due ? 1 : before.attempts},
          period_end = ${due ? new Date(before.period_end.getTime() + before.every_weeks * week) : before.period_end}
        where ref = ${before.ref} returning *`;
      if (!due || s!.status !== "active") return;
      const id = simId("in_sim_");
      if (s!.card === "good") {
        await sql`update sim_subscriptions set renewals_paid = renewals_paid + amount where ref = ${s!.ref}`;
        return bill(s!, "invoice.paid", id, false);
      }
      await sql`update sim_subscriptions set status = 'past_due', open_bill = ${id} where ref = ${s!.ref}`;
      await bill(s!, "invoice.payment_failed", id, false);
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
      const s = await get(plan.provider_ref!);
      if (!s.open_bill) return;
      const id = s.open_bill;
      const paid = s.card === "good";
      const [after] = await sql<SimSubscription[]>`
        update sim_subscriptions set attempts = attempts + 1, renewals_paid = renewals_paid + ${paid ? s.amount : 0},
          status = ${paid ? "active" : "past_due"}, open_bill = ${paid ? null : id}
        where ref = ${s.ref} and open_bill = ${id} returning *`;
      if (after) await bill(after, paid ? "invoice.paid" : "invoice.payment_failed", id, false);
    },

    async renewalsPaid(plan) {
      const [row] = await sql<{ renewals_paid: number }[]>`select renewals_paid from sim_subscriptions where ref = ${plan.provider_ref!}`;
      return row?.renewals_paid ?? 0;
    },
  };
}
