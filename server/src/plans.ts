// Weekly flowers. The billing company keeps the calendar and charges the saved card; this file mirrors
// what it reports and books the money.
import { type Bill, type PlanAction, type PlanRow, readBillingEvent } from "./billing/types.ts";
import type { Context } from "./context.ts";
import { ApiError } from "./errors.ts";
import { logEvent } from "./payments/settle.ts";

export async function findPlan(ctx: Context, userId: string, planId: string): Promise<PlanRow> {
  const [plan] = await ctx.sql<PlanRow[]>`select * from subscriptions where id = ${planId} and user_id = ${userId}`;
  if (!plan) throw new ApiError(404, "plan_not_found");
  return plan;
}

/** Copies the current truth from the billing company: after every webhook and every action. */
export async function syncPlan(ctx: Context, plan: PlanRow): Promise<PlanRow> {
  if (!plan.provider_ref) return plan;
  const s = await ctx.billing.state(plan);
  const [after] = await ctx.sql<PlanRow[]>`
    update subscriptions set status = ${s.status}, period_end = ${s.periodEnd}, clock_at = ${s.clockAt},
      skip_next = ${s.skipNext}, card_label = ${s.cardLabel}, updated_at = now()
    where id = ${plan.id} returning *`;
  return after!;
}

async function saveBill(ctx: Context, plan: PlanRow, bill: Bill, outcome: "paid" | "failed"): Promise<void> {
  // "paid" is final: a late message about an earlier failed attempt must not hide it.
  await ctx.sql`
    insert into subscription_invoices (id, subscription_id, user_id, amount, currency, status, attempts, period_start, paid_at, at)
    values (${bill.id}, ${plan.id}, ${plan.user_id}, ${bill.due}, ${bill.currency}, ${outcome}, ${bill.attempts},
            ${bill.periodStart}, ${outcome === "paid" ? new Date() : null}, ${bill.createdAt})
    on conflict (id) do update set
      status = case when subscription_invoices.status = 'paid' then 'paid' else excluded.status end,
      attempts = greatest(subscription_invoices.attempts, excluded.attempts),
      paid_at = coalesce(subscription_invoices.paid_at, excluded.paid_at)`;
}

/** Books a renewal once, however often it is reported. The first bill is booked by the checkout. */
async function bookRenewal(ctx: Context, plan: PlanRow, bill: Bill): Promise<void> {
  if (bill.first || bill.paid === 0) return;
  await ctx.sql.begin(async (tx) => {
    const [entry] = await tx<{ id: number }[]>`
      insert into ledger_entries (key, user_id, order_id, kind)
      values (${`invoice:${bill.id}`}, ${plan.user_id}, ${plan.order_id}, 'invoice') on conflict (key) do nothing returning id`;
    if (!entry) return;
    await tx`
      insert into ledger_lines (entry_id, account, currency, amount) values
        (${entry.id}, 'provider:stripe', ${bill.currency}, ${bill.paid}),
        (${entry.id}, 'subscriptions', ${bill.currency}, ${-bill.paid})`;
  });
}

const outcomes: Record<string, "paid" | "failed"> = { "invoice.paid": "paid", "invoice.payment_failed": "failed" };

export async function onBillingEvent(ctx: Context, type: string, payload: unknown): Promise<string> {
  const event = readBillingEvent(payload);
  if (!event) return "not about a subscription";
  const [plan] = await ctx.sql<PlanRow[]>`select * from subscriptions where provider_ref = ${event.subscription}`;
  if (!plan) return "unknown subscription";
  const outcome = outcomes[type];
  if (event.bill && outcome) {
    await saveBill(ctx, plan, event.bill, outcome);
    if (outcome === "paid") await bookRenewal(ctx, plan, event.bill);
  }
  const after = await syncPlan(ctx, plan);
  const renewal = Boolean(event.bill && !event.bill.first && outcome);
  if (renewal || after.status !== plan.status) {
    await logEvent(ctx.sql, { userId: plan.user_id, orderId: plan.order_id }, {
      source: "webhook",
      type: renewal ? (outcome === "paid" ? "plan.renewed" : "plan.payment_failed") : "plan.changed",
      detail: {
        from: plan.status,
        to: after.status,
        ...(event.bill ? { amount: event.bill.due, currency: plan.currency } : {}),
      },
    });
  }
  return `${type}: ${plan.status} -> ${after.status}`;
}

const running = (p: PlanRow) => Boolean(p.provider_ref) && p.status !== "canceled" && p.status !== "incomplete";

export async function changePlan(ctx: Context, plan: PlanRow, action: PlanAction): Promise<PlanRow> {
  const fresh = await syncPlan(ctx, plan);
  if (!running(fresh)) throw new ApiError(409, "plan_not_running");
  if (action === "skip" && (fresh.skip_next || fresh.status !== "active")) throw new ApiError(409, "cannot_skip");
  if (action === "pause" && fresh.status !== "active") throw new ApiError(409, "cannot_pause");
  if (action === "resume" && fresh.status !== "paused") throw new ApiError(409, "not_paused");
  await ctx.billing.change(fresh, action);
  await logEvent(ctx.sql, { userId: plan.user_id, orderId: plan.order_id }, { source: "app", type: `plan.${action}` });
  return syncPlan(ctx, fresh);
}

/** Jumps past the next charge. The billing company works through it in the background. */
export async function jumpToNextCharge(ctx: Context, plan: PlanRow): Promise<PlanRow> {
  const fresh = await syncPlan(ctx, plan);
  if (!running(fresh) || !fresh.period_end) throw new ApiError(409, "plan_not_running");
  if (await ctx.billing.clockBusy(fresh)) throw new ApiError(409, "clock_busy");
  // Stripe leaves a new bill open for an hour before it charges the card.
  const to = new Date(fresh.period_end.getTime() + 2 * 3_600_000);
  await logEvent(ctx.sql, { userId: plan.user_id, orderId: plan.order_id }, {
    source: "lab",
    type: "plan.clock_moved",
    detail: { to: to.toISOString() },
  });
  await ctx.billing.moveClock(fresh, to);
  return syncPlan(ctx, fresh);
}

export async function useCard(ctx: Context, plan: PlanRow, card: "good" | "declining"): Promise<PlanRow> {
  if (!running(plan)) throw new ApiError(409, "plan_not_running");
  await ctx.billing.useCard(plan, card);
  return syncPlan(ctx, plan);
}

/** Pays the overdue bill with the saved card and brings the plan back. */
export async function payOverdue(ctx: Context, plan: PlanRow): Promise<PlanRow> {
  await ctx.billing.payOverdue(plan).catch((error: { type?: string; code?: string }) => {
    if (error.type === "StripeCardError") throw new ApiError(402, "declined", { code: error.code });
    throw error;
  });
  return syncPlan(ctx, plan);
}
