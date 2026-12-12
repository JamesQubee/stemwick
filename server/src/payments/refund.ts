import type { Context } from "../context.ts";
import { ApiError } from "../errors.ts";
import { ProviderRefusal } from "../providers/types.ts";
import { parseFacts } from "./facts.ts";
import type { OrderRow, PaymentRow } from "./rows.ts";
import { learn, logEvent } from "./settle.ts";

/** Gives back all or part of a payment. The same [requestKey] never refunds twice. */
export async function refundPayment(
  ctx: Context,
  userId: string,
  paymentId: string,
  opts: { amount?: number; reason: string; requestKey: string },
): Promise<PaymentRow> {
  const { payment, refund } = (await ctx.sql.begin(async (tx) => {
    const [found] = await tx<PaymentRow[]>`select order_id from payments where id = ${paymentId} and user_id = ${userId}`;
    if (!found) throw new ApiError(404, "payment_not_found");
    await tx<OrderRow[]>`select id from orders where id = ${found.order_id} for update`;
    const [payment] = await tx<PaymentRow[]>`select * from payments where id = ${paymentId} for update`;
    const [again] = await tx<{ id: string; amount: number }[]>`
      select id, amount from refunds where payment_id = ${paymentId} and request_key = ${opts.requestKey}`;
    if (again) return { payment: payment!, refund: again };
    const f = parseFacts(payment!.facts);
    // Refunds on their way count as given, or two quick taps could return more than was paid.
    const [open] = await tx<{ total: number }[]>`
      select coalesce(sum(amount), 0)::bigint as total from refunds where payment_id = ${paymentId} and state = 'pending'`;
    const left = f.captured - f.refunded - open!.total;
    const amount = opts.amount ?? left;
    if (left <= 0) throw new ApiError(409, "nothing_to_refund");
    if (amount <= 0 || amount > left) throw new ApiError(422, "refund_too_large", { left });
    const [refund] = await tx<{ id: string; amount: number }[]>`
      insert into refunds (payment_id, user_id, amount, reason, request_key)
      values (${paymentId}, ${userId}, ${amount}, ${opts.reason}, ${opts.requestKey}) returning id, amount`;
    await logEvent(tx, { userId, orderId: found.order_id, paymentId }, {
      source: "app",
      type: "refund.asked",
      detail: { amount, currency: payment!.currency, reason: opts.reason },
    });
    return { payment: payment!, refund: refund! };
  })) as { payment: PaymentRow; refund: { id: string; amount: number } };

  try {
    const made = await ctx.providers[payment.provider].refund(payment.provider_ref!, payment, refund.amount, `refund_${refund.id}`);
    // The refund leaves "pending" in the same breath as the money is booked as returned.
    const after = await learn(ctx, payment.id, made.facts, {
      source: "provider",
      type: "refund.done",
      detail: { amount: refund.amount, currency: payment.currency },
    });
    await ctx.sql`update refunds set state = 'succeeded', provider_ref = ${made.ref} where id = ${refund.id}`;
    return after;
  } catch (error) {
    // Only a clear "no" ends the refund. After a timeout nobody knows whether the money left, so it
    // stays pending, and repeating the request repeats the same key.
    if (error instanceof ProviderRefusal) {
      await ctx.sql`update refunds set state = 'failed' where id = ${refund.id} and state = 'pending'`;
      throw new ApiError(422, "provider_refused", { code: error.code });
    }
    throw error;
  }
}
