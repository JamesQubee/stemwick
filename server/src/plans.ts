// Weekly flowers. The billing company keeps the calendar and charges the saved card; this file mirrors
// what it reports and books the money.
import { type Bill, type PlanAction, type PlanRow, readBillingEvent } from "./billing/types.ts";
import type { Context } from "./context.ts";
import { ApiError } from "./errors.ts";
import { logEvent } from "./payments/settle.ts";
import { patience } from "./payments/start.ts";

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

/**
 * Writes a bill down and books a paid renewal, both or neither. Returns false if there was nothing new
 * in it, so a bill that is reported twice is booked and announced once. "Paid" is final: a late message
 * about an earlier failed attempt must not hide it.
 */
async function record(ctx: Context, plan: PlanRow, bill: Bill): Promise<boolean> {
  const paid = bill.paid > 0;
  // Nothing to pay (a skipped week), or not tried yet.
  if (bill.due === 0 || (!paid && bill.attempts === 0)) return false;
  return (await ctx.sql.begin(async (tx) => {
    const [news] = await tx`
      insert into subscription_invoices (id, subscription_id, user_id, amount, currency, status, attempts, period_start, paid_at, at)
      values (${bill.id}, ${plan.id}, ${plan.user_id}, ${bill.due}, ${bill.currency}, ${paid ? "paid" : "failed"}, ${bill.attempts},
              ${bill.periodStart}, ${paid ? new Date() : null}, ${bill.createdAt})
      on conflict (id) do update set status = excluded.status, attempts = excluded.attempts, paid_at = excluded.paid_at
        where subscription_invoices.status <> 'paid' and (excluded.status = 'paid' or excluded.attempts > subscription_invoices.attempts)
      returning id`;
    if (!news) return false;
    // The first bill is booked by the checkout.
    if (paid && !bill.first) {
      const [entry] = await tx<{ id: number }[]>`
        insert into ledger_entries (key, user_id, order_id, kind)
        values (${`invoice:${bill.id}`}, ${plan.user_id}, ${plan.order_id}, 'invoice') returning id`;
      await tx`
        insert into ledger_lines (entry_id, account, currency, amount) values
          (${entry!.id}, 'provider:stripe', ${bill.currency}, ${bill.paid}),
          (${entry!.id}, 'subscriptions', ${bill.currency}, ${-bill.paid})`;
    }
    return true;
  })) as boolean;
}

const announce = (ctx: Context, plan: PlanRow, after: PlanRow, source: "webhook" | "server", bill: Bill | null) =>
  logEvent(ctx.sql, { userId: plan.user_id, orderId: plan.order_id }, {
    source,
    type: bill ? (bill.paid > 0 ? "plan.renewed" : "plan.payment_failed") : "plan.changed",
    detail: { from: plan.status, to: after.status, ...(bill ? { amount: bill.due, currency: plan.currency } : {}) },
  });

/** Compares our list of bills with the billing company's, for when a webhook was lost. */
export async function reconcilePlan(ctx: Context, plan: PlanRow): Promise<PlanRow> {
  await ctx.sql`update subscriptions set checked_at = now() where id = ${plan.id}`;
  const missed: Bill[] = [];
  for (const bill of await ctx.billing.bills(plan)) if ((await record(ctx, plan, bill)) && !bill.first) missed.push(bill);
  const after = await syncPlan(ctx, plan);
  for (const bill of missed.reverse()) await announce(ctx, plan, after, "server", bill);
  return after;
}

/** The plan as the billing company sees it. Bills are compared too, if that was not done just now. */
export async function refreshPlan(ctx: Context, plan: PlanRow): Promise<PlanRow> {
  const fresh = plan.checked_at && Date.now() - plan.checked_at.getTime() < patience;
  return fresh || !plan.provider_ref ? syncPlan(ctx, plan) : reconcilePlan(ctx, plan);
}

export async function onBillingEvent(ctx: Context, type: string, payload: unknown): Promise<string> {
  const event = readBillingEvent(payload);
  if (!event) return "not about a subscription";
  const [plan] = await ctx.sql<PlanRow[]>`select * from subscriptions where provider_ref = ${event.subscription}`;
  if (!plan) return "unknown subscription";
  const reported = type === "invoice.paid" || type === "invoice.payment_failed" ? event.bill : null;
  const news = reported !== null && (await record(ctx, plan, reported));
  const after = await syncPlan(ctx, plan);
  if (news && !reported.first) await announce(ctx, plan, after, "webhook", reported);
  else if (after.status !== plan.status) await announce(ctx, plan, after, "webhook", null);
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
  // A week of bills may have passed: compare them at the next look.
  await ctx.sql`update subscriptions set checked_at = null where id = ${plan.id}`;
  return syncPlan(ctx, fresh);
}

export async function useCard(ctx: Context, plan: PlanRow, card: "good" | "declining"): Promise<PlanRow> {
  if (!running(plan)) throw new ApiError(409, "plan_not_running");
  await ctx.billing.useCard(plan, card);
  return syncPlan(ctx, plan);
}

/** Pays the overdue bill with the saved card and brings the plan back. */
export async function payOverdue(ctx: Context, plan: PlanRow): Promise<PlanRow> {
  if (!running(plan)) throw new ApiError(409, "plan_not_running");
  await ctx.billing.payOverdue(plan).catch((error: { type?: string; code?: string }) => {
    if (error.type === "StripeCardError") throw new ApiError(402, "declined", { code: error.code });
    throw error;
  });
  return syncPlan(ctx, plan);
}
