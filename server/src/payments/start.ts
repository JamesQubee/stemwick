import type { PlanRow } from "../billing/types.ts";
import type { Context } from "../context.ts";
import { ApiError } from "../errors.ts";
import { type Created, ProviderRefusal } from "../providers/types.ts";
import { isSettled } from "./facts.ts";
import { offerOf } from "./methods.ts";
import type { Method, OrderRow, PaymentRow } from "./rows.ts";
import { isHeld, learn, logEvent } from "./settle.ts";

export async function findOrder(ctx: Context, userId: string, orderId: string): Promise<OrderRow> {
  const [order] = await ctx.sql<OrderRow[]>`select * from orders where id = ${orderId} and user_id = ${userId}`;
  if (!order) throw new ApiError(404, "order_not_found");
  return order;
}

/**
 * Starts one attempt to pay. [requestKey] is made by the app before the first try and kept until it
 * has an answer, so a double tap, a retry after a lost connection or a restart of the app all land on
 * the same payment.
 */
export async function startPayment(
  ctx: Context,
  userId: string,
  orderId: string,
  method: Method,
  requestKey: string,
): Promise<PaymentRow> {
  const { payment, order, repeated } = (await ctx.sql.begin(async (tx) => {
    const [order] = await tx<OrderRow[]>`select * from orders where id = ${orderId} and user_id = ${userId} for update`;
    if (!order) throw new ApiError(404, "order_not_found");
    const [again] = await tx<PaymentRow[]>`
      select * from payments where user_id = ${userId} and request_key = ${requestKey}`;
    if (again) {
      if (again.order_id !== orderId || again.method !== method) throw new ApiError(422, "key_reused");
      await logEvent(tx, { userId, orderId, paymentId: again.id }, { source: "server", type: "request.repeated" });
      return { payment: again, order, repeated: true };
    }
    if (order.status !== "open") throw new ApiError(409, "order_closed", { status: order.status });
    const offer = offerOf(order.region, order.kind, method);
    if (!offer) throw new ApiError(422, "method_unavailable");
    const [underway] = await tx`select 1 from payments where order_id = ${order.id} and state = 'processing'`;
    if (underway) throw new ApiError(409, "payment_underway");
    if (order.kind === "plan") {
      // One subscription has one first bill. Card, Apple Pay and Google Pay all pay that same bill.
      const [open] = await tx<PaymentRow[]>`
        update payments set method = ${method}
        where order_id = ${order.id} and state in ('created', 'requires_action', 'failed') returning *`;
      if (open) return { payment: open, order, repeated: true };
    }
    const [payment] = await tx<PaymentRow[]>`
      insert into payments (order_id, user_id, provider, method, currency, amount, capture, request_key)
      values (${order.id}, ${userId}, ${offer.provider}, ${method}, ${order.currency}, ${order.amount},
              ${order.kind === "class" && offer.hold ? "manual" : "automatic"}, ${requestKey})
      returning *`;
    await logEvent(tx, { userId, orderId, paymentId: payment!.id }, {
      source: "app",
      type: "payment.started",
      detail: { method, amount: order.amount, currency: order.currency },
    });
    return { payment: payment!, order, repeated: false };
  })) as { payment: PaymentRow; order: OrderRow; repeated: boolean };

  if (!repeated) {
    await closeOthers(ctx, payment);
    const [now] = await ctx.sql<OrderRow[]>`select status from orders where id = ${order.id}`;
    if (now!.status !== "open") {
      // One of them turned out to be paid. This attempt is not needed any more.
      await cancelPayment(ctx, payment);
      throw new ApiError(409, "order_closed", { status: now!.status });
    }
  }
  return payment.provider_ref ? payment : openAtProvider(ctx, payment, order);
}

/** Also finishes a start that was cut off between our database and the provider. */
export async function openAtProvider(ctx: Context, payment: PaymentRow, order: OrderRow): Promise<PaymentRow> {
  const provider = ctx.providers[payment.provider];
  try {
    const made = order.kind === "plan" ? await openPlan(ctx, payment, order) : await provider.create(payment, order, `create_${payment.id}`);
    await ctx.sql`
      update payments set provider_ref = ${made.ref}, action = ${ctx.sql.json(made.action as never)},
        expires_at = ${made.expiresAt ?? null}
      where id = ${payment.id} and provider_ref is null`;
    return await learn(ctx, payment.id, made.facts, { source: "provider", type: "payment.opened", detail: { ref: made.ref } });
  } catch (error) {
    if (!(error instanceof ProviderRefusal)) throw error;
    await learn(ctx, payment.id, { attempt: { at: Date.now(), status: "failed", code: error.code } }, {
      source: "provider",
      type: "payment.refused",
      detail: { code: error.code },
    });
    throw new ApiError(422, "provider_refused", { code: error.code });
  }
}

/** The first bill of a subscription is an ordinary payment; the billing company opens it. */
async function openPlan(ctx: Context, payment: PaymentRow, order: OrderRow): Promise<Created> {
  const [plan] = await ctx.sql<PlanRow[]>`select * from subscriptions where order_id = ${order.id}`;
  if (!plan) throw new Error("order without a plan");
  const made = await ctx.billing.open(plan, payment, order, `create_${payment.id}`);
  await ctx.sql`
    update subscriptions set provider_ref = ${made.subscription}, clock_ref = ${made.clock}, updated_at = now() where id = ${plan.id}`;
  return made;
}

/** The customer chose another way to pay: close the unpaid attempts before this one. */
async function closeOthers(ctx: Context, current: PaymentRow): Promise<void> {
  const others = await ctx.sql<PaymentRow[]>`
    select * from payments where order_id = ${current.order_id} and id <> ${current.id}
      and state in ('created', 'requires_action', 'failed')`;
  for (const p of others) {
    await cancelPayment(ctx, p).catch((error) => {
      // No answer. If that one is paid after all, whichever payment confirms the order second is returned.
      console.error("close", p.id, (error as Error).message);
    });
  }
}

/**
 * Closes an attempt to pay. If the money has moved in the meantime, that counts: the answer is then a
 * paid payment. A deposit that is already held is not touched; see cancelBooking().
 */
export async function cancelPayment(ctx: Context, p: PaymentRow): Promise<PaymentRow> {
  if (isHeld(p.state)) return p;
  if (!p.provider_ref) return learn(ctx, p.id, { closed: "canceled" }, { source: "server", type: "payment.closed" });
  const provider = ctx.providers[p.provider];
  try {
    return await learn(ctx, p.id, await provider.cancel(p.provider_ref, `cancel_${p.id}`), { source: "server", type: "payment.closed" });
  } catch (error) {
    if (!(error instanceof ProviderRefusal)) throw error;
    return learn(ctx, p.id, await provider.look(p.provider_ref), { source: "server", type: "provider.asked" });
  }
}

/** How long to wait for a webhook before asking the provider ourselves. */
export const patience = 4_000;

/** Current state of a payment. If no webhook came for a while, asks the provider. */
export async function refresh(ctx: Context, userId: string, paymentId: string, wait = patience): Promise<PaymentRow> {
  const [p] = await ctx.sql<PaymentRow[]>`
    update payments set checked_at = case when due then now() else checked_at end
    from (select id as pid, provider_ref is not null and coalesce(checked_at, created_at) < now() - ${`${wait} milliseconds`}::interval as due
          from payments where id = ${paymentId} and user_id = ${userId} for update) q
    where payments.id = q.pid
    returning payments.*, q.due`;
  if (!p) throw new ApiError(404, "payment_not_found");
  const due = (p as PaymentRow & { due: boolean }).due;
  if (!due || isSettled(p.state)) return p;
  const facts = await ctx.providers[p.provider].look(p.provider_ref!);
  return learn(ctx, p.id, facts, { source: "server", type: "provider.asked" });
}
