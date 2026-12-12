// The only place where a payment changes. Webhooks, answers from the provider and the server's own
// questions all end up in learn().
import type { Context } from "../context.ts";
import type { Db, Tx } from "../db.ts";
import { holdsMoney, type Facts, merge, noFacts, parseFacts, type PaymentState, stateOf } from "./facts.ts";
import type { OrderRow, PaymentRow } from "./rows.ts";

export type Source = "app" | "server" | "provider" | "webhook" | "lab";
export type News = { source: Source; type: string; detail?: Record<string, unknown> };

export const isHeld = (s: PaymentState) => s === "authorized" || holdsMoney(s);

export async function logEvent(
  sql: Db,
  about: { userId: string; orderId?: string | null; paymentId?: string | null },
  news: News,
  from: PaymentState | null = null,
  to: PaymentState | null = null,
): Promise<void> {
  await sql`
    insert into payment_events (user_id, order_id, payment_id, source, type, from_state, to_state, detail)
    values (${about.userId}, ${about.orderId ?? null}, ${about.paymentId ?? null}, ${news.source}, ${news.type},
            ${from}, ${to}, ${sql.json((news.detail ?? {}) as never)})`;
}

/**
 * Adds facts to a payment and does what follows from them, in one transaction: confirms the order,
 * books the money, frees a seat. Knowing something twice changes nothing.
 */
export async function learn(ctx: Context, paymentId: string, facts: Partial<Facts>, news: News): Promise<PaymentRow> {
  const payment = await ctx.sql.begin(async (tx) => {
    // Always the order first, then the payment, so that two webhooks cannot lock each other out.
    const [found] = await tx<{ order_id: string }[]>`select order_id from payments where id = ${paymentId}`;
    if (!found) throw new Error(`no payment ${paymentId}`);
    const [order] = await tx<OrderRow[]>`select * from orders where id = ${found.order_id} for update`;
    const [before] = await tx<PaymentRow[]>`select * from payments where id = ${paymentId} for update`;
    if (!order || !before) throw new Error(`no payment ${paymentId}`);

    const known = parseFacts(before.facts);
    const now = merge(known, { ...noFacts, ...facts });
    const state = stateOf(now);
    const about = { userId: before.user_id, orderId: order.id, paymentId };

    if (JSON.stringify(known) === JSON.stringify(now)) {
      if (news.source === "webhook") await logEvent(tx, about, { ...news, detail: { ...news.detail, nothingNew: true } }, state, state);
      return before;
    }

    let surplus = before.surplus;
    if (!isHeld(before.state) && isHeld(state)) {
      surplus = !(await accept(tx, order, before, now));
    }
    await book(tx, order, before, known, now, surplus);

    const [after] = await tx<PaymentRow[]>`
      update payments set facts = ${tx.json(now as never)}, state = ${state}, surplus = ${surplus},
        error_code = ${state === "failed" ? (now.attempt.code ?? "declined") : null}, updated_at = clock_timestamp()
      where id = ${paymentId} returning *`;

    if (!surplus) await afterwards(tx, order, before.state, state);
    if (state !== before.state || news.source !== "server") {
      await logEvent(tx, about, surplus && !before.surplus ? { ...news, detail: { ...news.detail, surplus: true } } : news, before.state, state);
    }
    return after!;
  });

  return needsReturn(payment as PaymentRow) ? giveBack(ctx, payment as PaymentRow) : (payment as PaymentRow);
}

/** May this money confirm the order? If not, it is surplus and goes back. */
async function accept(tx: Tx, order: OrderRow, payment: PaymentRow, now: Facts): Promise<boolean> {
  const enough = Math.max(now.authorized, now.captured) >= payment.amount;
  // Paid after the code had expired: the price or the seat may be gone, so it does not count.
  if (order.status !== "open" || !enough || now.closed) return false;
  const [rival] = await tx`
    select 1 from payments where order_id = ${order.id} and id <> ${payment.id} and not surplus
      and state in ('authorized', 'paid', 'partially_refunded', 'refunded')`;
  if (rival) return false;
  if (order.kind === "class") {
    const { sessionId, seat } = order.detail as { sessionId: string; seat: number };
    // The seat is still ours if our hold is on it, or if it lapsed and nobody else has taken it since.
    const [seatRow] = await tx`
      update seats set order_id = ${order.id}, holder = ${order.user_id}, hold_until = null
      where session_id = ${sessionId} and seat = ${seat} and order_id is null
        and (holder = ${order.user_id} or holder is null or hold_until < now())
      returning seat`;
    if (!seatRow) return false;
  }
  await tx`update orders set status = 'confirmed', confirmed_at = now() where id = ${order.id}`;
  return true;
}

/** Books money that moved. Holds are not money yet and are not booked. */
async function book(tx: Tx, order: OrderRow, payment: PaymentRow, known: Facts, now: Facts, surplus: boolean) {
  // The same account takes the money and gives it back, so a returned surplus nets to zero on its own.
  const account = surplus ? "to_return" : { shop: "sales", class: "deposits", plan: "subscriptions" }[order.kind];
  const taken = now.captured - known.captured;
  if (taken > 0) await post(tx, `charge:${payment.id}:${now.captured}`, "charge", order, payment, account, taken);
  const back = now.refunded - known.refunded;
  if (back > 0) await post(tx, `refund:${payment.id}:${now.refunded}`, "refund", order, payment, account, -back);
}

async function post(
  tx: Tx,
  key: string,
  kind: "charge" | "refund",
  order: OrderRow,
  payment: PaymentRow,
  account: string,
  amount: number,
) {
  const [entry] = await tx<{ id: number }[]>`
    insert into ledger_entries (key, user_id, order_id, payment_id, kind)
    values (${key}, ${payment.user_id}, ${order.id}, ${payment.id}, ${kind})
    on conflict (key) do nothing returning id`;
  if (!entry) return;
  await tx`
    insert into ledger_lines (entry_id, account, currency, amount) values
      (${entry.id}, ${`provider:${payment.provider}`}, ${payment.currency}, ${amount}),
      (${entry.id}, ${account}, ${payment.currency}, ${-amount})`;
}

async function afterwards(tx: Tx, order: OrderRow, from: PaymentState, to: PaymentState) {
  if (from === to) return;
  const over = to === "refunded" ? "refunded" : isHeld(from) && (to === "canceled" || to === "expired") ? "canceled" : null;
  if (!over) return;
  await tx`update orders set status = ${over} where id = ${order.id}`;
  await tx`update seats set order_id = null, holder = null, hold_until = null where order_id = ${order.id}`;
}

function needsReturn(p: PaymentRow): boolean {
  if (!p.surplus || !p.provider_ref) return false;
  const f = parseFacts(p.facts);
  return f.captured > f.refunded || stateOf(f) === "authorized";
}

/** Returns surplus money. If this fails, sweep() tries again; the key makes sure it happens once. */
export async function giveBack(ctx: Context, p: PaymentRow): Promise<PaymentRow> {
  const provider = ctx.providers[p.provider];
  const f = parseFacts(p.facts);
  const facts =
    f.captured > 0
      ? (await provider.refund(p.provider_ref!, p, f.captured - f.refunded, `surplus_${p.id}`)).facts
      : await provider.cancel(p.provider_ref!, `surplus_${p.id}`);
  return learn(ctx, p.id, facts, { source: "server", type: "surplus.returned" });
}

/** Safety net for a crash between taking a surplus payment and returning it. */
export async function sweep(ctx: Context): Promise<number> {
  const rows = await ctx.sql<PaymentRow[]>`
    select * from payments where surplus and state in ('authorized', 'paid', 'partially_refunded')
      and updated_at < now() - interval '30 seconds' limit 20`;
  for (const p of rows) await giveBack(ctx, p);
  return rows.length;
}
