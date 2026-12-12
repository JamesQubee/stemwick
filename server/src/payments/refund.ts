import type { Context } from "../context.ts";
import { ApiError } from "../errors.ts";
import { ProviderRefusal } from "../providers/types.ts";
import { parseFacts } from "./facts.ts";
import type { OrderRow, PaymentRow } from "./rows.ts";
import { learn, logEvent } from "./settle.ts";

export type RefundRow = { id: string; payment_id: string; amount: number; reason: string; item: string | null; state: "pending" | "succeeded" | "failed" };
type Wanted = {
  amount?: number;
  reason: string;
  requestKey: string;
  /** The order line it is for, and how many pieces of it were sold: each can be returned once. */
  line?: { item: string; qty: number };
};

/** Gives back all or part of a payment. The same request key never refunds twice. */
export async function refundPayment(ctx: Context, userId: string, paymentId: string, want: Wanted): Promise<PaymentRow> {
  const finished = await finishEarlier(ctx, userId, paymentId, want);
  if (finished) return finished;

  const refund = (await ctx.sql.begin(async (tx) => {
    const [found] = await tx<PaymentRow[]>`select order_id from payments where id = ${paymentId} and user_id = ${userId}`;
    if (!found) throw new ApiError(404, "payment_not_found");
    await tx<OrderRow[]>`select id from orders where id = ${found.order_id} for update`;
    const [payment] = await tx<PaymentRow[]>`select * from payments where id = ${paymentId} for update`;
    const [again] = await tx<RefundRow[]>`select * from refunds where payment_id = ${paymentId} and request_key = ${want.requestKey}`;
    if (again) return again;
    const f = parseFacts(payment!.facts);
    // Refunds on their way count as given, or two quick taps could return more than was paid.
    const [sofar] = await tx<{ open: number; pieces: number }[]>`
      select coalesce(sum(amount) filter (where state = 'pending'), 0)::bigint as open,
        count(*) filter (where state <> 'failed' and item = ${want.line?.item ?? null})::int as pieces
      from refunds where payment_id = ${paymentId}`;
    const left = f.captured - f.refunded - sofar!.open;
    const amount = want.amount ?? left;
    if (left <= 0) throw new ApiError(409, sofar!.open > 0 ? "refund_underway" : "nothing_to_refund");
    if (want.line && sofar!.pieces >= want.line.qty) throw new ApiError(409, "already_refunded");
    if (amount <= 0 || amount > left) throw new ApiError(422, "refund_too_large", { left });
    const [made] = await tx<RefundRow[]>`
      insert into refunds (payment_id, user_id, amount, reason, item, request_key)
      values (${paymentId}, ${userId}, ${amount}, ${want.reason}, ${want.line?.item ?? null}, ${want.requestKey}) returning *`;
    await logEvent(tx, { userId, orderId: found.order_id, paymentId }, {
      source: "app",
      type: "refund.asked",
      detail: { amount, currency: payment!.currency, reason: want.reason },
    });
    return made!;
  })) as RefundRow;
  return carryOut(ctx, refund);
}

/**
 * A refund that never got its answer is finished first. If it was the same wish, the customer has
 * simply pressed again after leaving the page, and that was it.
 */
async function finishEarlier(ctx: Context, userId: string, paymentId: string, want: Wanted): Promise<PaymentRow | null> {
  const earlier = await ctx.sql<RefundRow[]>`
    update refunds set tried_at = now()
    where payment_id = ${paymentId} and user_id = ${userId} and state = 'pending' and tried_at < now() - interval '5 seconds'
    returning *`;
  let same: PaymentRow | null = null;
  for (const refund of earlier) {
    const after = await carryOut(ctx, refund).catch((error) => {
      if (error instanceof ApiError) return null;
      throw error;
    });
    if (refund.item === (want.line?.item ?? null) && refund.reason === want.reason) same = after;
  }
  return same;
}

/** Asks the provider for a refund that is already written down. Safe to repeat: the key is its id. */
export async function carryOut(ctx: Context, refund: RefundRow): Promise<PaymentRow> {
  const [payment] = await ctx.sql<PaymentRow[]>`select * from payments where id = ${refund.payment_id}`;
  if (!payment?.provider_ref) throw new Error(`refund ${refund.id} has no payment`);
  try {
    const made = await ctx.providers[payment.provider].refund(payment.provider_ref, payment, refund.amount, `refund_${refund.id}`);
    return await learn(
      ctx,
      payment.id,
      made.facts,
      { source: "provider", type: "refund.done", detail: { amount: refund.amount, currency: payment.currency } },
      // In the same transaction, or a crash in between would count this money twice.
      (tx) => tx`update refunds set state = 'succeeded', provider_ref = ${made.ref} where id = ${refund.id}`,
    );
  } catch (error) {
    // Only a clear "no" ends the refund. After a timeout nobody knows whether the money left, so it
    // stays pending and is repeated with the same key: by the next request or by sweep().
    if (error instanceof ProviderRefusal) {
      await ctx.sql`update refunds set state = 'failed' where id = ${refund.id} and state = 'pending'`;
      throw new ApiError(422, "provider_refused", { code: error.code });
    }
    throw error;
  }
}
