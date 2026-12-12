// What the app gets to see. Nothing here leaks provider payloads or another visitor's data.
import type { PlanRow } from "./billing/types.ts";
import type { Context } from "./context.ts";
import { isSettled, parseFacts } from "./payments/facts.ts";
import type { OrderRow, PaymentRow } from "./payments/rows.ts";

export function paymentView(p: PaymentRow) {
  const f = parseFacts(p.facts);
  return {
    id: p.id,
    orderId: p.order_id,
    provider: p.provider,
    method: p.method,
    currency: p.currency,
    amount: p.amount,
    state: p.state,
    authorized: f.authorized,
    captured: f.captured,
    refunded: f.refunded,
    surplus: p.surplus,
    action: isSettled(p.state) ? null : p.action,
    errorCode: p.error_code,
    expiresAt: p.expires_at,
    createdAt: p.created_at,
  };
}

export function planView(p: PlanRow) {
  return {
    id: p.id,
    orderId: p.order_id,
    size: p.size,
    everyWeeks: p.every_weeks,
    currency: p.currency,
    amount: p.amount,
    status: p.status,
    /** Time as this plan sees it: the lab can move it forward. */
    now: p.clock_at,
    nextChargeAt: p.status === "active" || p.status === "past_due" ? p.period_end : null,
    skipped: p.skip_next,
    card: p.card_label,
    createdAt: p.created_at,
  };
}

export async function orderViews(ctx: Context, orders: OrderRow[]) {
  if (!orders.length) return [];
  const payments = await ctx.sql<PaymentRow[]>`
    select * from payments where order_id in ${ctx.sql(orders.map((o) => o.id))} order by created_at`;
  return orders.map((o) => ({
    id: o.id,
    number: o.number,
    kind: o.kind,
    region: o.region,
    currency: o.currency,
    amount: o.amount,
    status: o.status,
    lines: o.lines,
    detail: o.detail,
    createdAt: o.created_at,
    confirmedAt: o.confirmed_at,
    payments: payments.filter((p) => p.order_id === o.id).map(paymentView),
  }));
}

type EventRow = {
  id: number;
  at: Date;
  source: string;
  type: string;
  from_state: string | null;
  to_state: string | null;
  order_id: string | null;
  payment_id: string | null;
  detail: Record<string, unknown>;
  number: number | null;
};

export async function feed(ctx: Context, userId: string, after: number, orderId?: string) {
  const rows = await ctx.sql<EventRow[]>`
    select * from (
      select e.*, o.number from payment_events e left join orders o on o.id = e.order_id
      where e.user_id = ${userId} and e.id > ${after} ${orderId ? ctx.sql`and e.order_id = ${orderId}` : ctx.sql``}
      order by e.id desc limit 80) latest
    order by id`;
  return rows.map((e) => ({
    id: e.id,
    at: e.at,
    source: e.source,
    type: e.type,
    from: e.from_state,
    to: e.to_state,
    orderId: e.order_id,
    order: e.number,
    paymentId: e.payment_id,
    detail: e.detail,
  }));
}
