// Counts the same money four ways: what the shop thinks, what the ledger says, what the payment
// company says, and whether any order was charged twice. After every accident all four must agree.
import type { PlanRow } from "../billing/types.ts";
import type { Context } from "../context.ts";
import { parseFacts } from "../payments/facts.ts";
import type { OrderRow, PaymentRow } from "../payments/rows.ts";
import { isHeld } from "../payments/settle.ts";

export type Audit = {
  currency: string;
  /** Orders that were paid for (or whose deposit is held). */
  orders: number;
  /** Payments that count for an order. Extra ones that were sent back are in [returned]. */
  charges: number;
  returned: number;
  /** Money kept, in minor units, by each of the three books. */
  shop: number;
  ledger: number;
  provider: number;
  difference: number;
  ok: boolean;
};

export async function audit(ctx: Context, userId: string, orderIds?: string[]): Promise<Audit[]> {
  const { sql } = ctx;
  const only = orderIds ? sql`and id in ${sql(orderIds.length ? orderIds : ["00000000-0000-0000-0000-000000000000"])}` : sql``;
  const orders = await sql<OrderRow[]>`select * from orders where user_id = ${userId} ${only} order by number desc limit 25`;
  if (!orders.length) return [];
  const ids = orders.map((o) => o.id);
  const [payments, plans, bills, ledger] = await Promise.all([
    sql<PaymentRow[]>`select * from payments where order_id in ${sql(ids)}`,
    sql<PlanRow[]>`select * from subscriptions where order_id in ${sql(ids)} and provider_ref is not null`,
    sql<{ subscription_id: string; amount: number; booked: boolean }[]>`
      select i.subscription_id, i.amount, e.id is not null as booked from subscription_invoices i
      join subscriptions s on s.id = i.subscription_id left join ledger_entries e on e.key = 'invoice:' || i.id
      where s.order_id in ${sql(ids)} and i.status = 'paid'`,
    sql<{ order_id: string; amount: number }[]>`
      select e.order_id, sum(l.amount)::bigint as amount from ledger_entries e join ledger_lines l on l.entry_id = e.id
      where e.order_id in ${sql(ids)} and l.account like 'provider:%' group by 1`,
  ]);

  const reported = new Map<string, number>();
  const add = (orderId: string, amount: number) => reported.set(orderId, (reported.get(orderId) ?? 0) + amount);
  await Promise.all([
    ...payments.map(async (p) => {
      if (!p.provider_ref) return;
      const f = parseFacts(await ctx.providers[p.provider].look(p.provider_ref));
      add(p.order_id, f.captured - f.refunded);
    }),
    ...plans.map(async (p) => add(p.order_id, await ctx.billing.renewalsPaid(p))),
  ]);

  const kept = (p: PaymentRow) => {
    const f = parseFacts(p.facts);
    return f.captured - f.refunded;
  };
  return [...new Set(orders.map((o) => o.currency))].map((currency) => {
    const mine = orders.filter((o) => o.currency === currency);
    const of = (id: string) => payments.filter((p) => p.order_id === id);
    const sum = (f: (o: OrderRow) => number) => mine.reduce((total, o) => total + f(o), 0);
    const counted = (o: OrderRow) => of(o.id).filter((p) => isHeld(p.state) && !p.surplus).length;
    const renewals = (o: OrderRow) => {
      const plan = plans.find((p) => p.order_id === o.id);
      // The first bill is already counted as a payment; only renewals are booked under "invoice:".
      return bills.filter((b) => b.subscription_id === plan?.id && b.booked).reduce((t, b) => t + b.amount, 0);
    };
    const shop = sum((o) => of(o.id).reduce((t, p) => t + kept(p), 0) + renewals(o));
    const booked = sum((o) => ledger.find((l) => l.order_id === o.id)?.amount ?? 0);
    const provider = sum((o) => reported.get(o.id) ?? 0);
    const difference = Math.max(shop, booked, provider) - Math.min(shop, booked, provider);
    // A booking that was canceled in time gave its deposit back and no longer counts on either side.
    const paidOrders = mine.filter((o) => o.confirmed_at && (o.status !== "canceled" || counted(o) > 0)).length;
    const charges = sum(counted);
    return {
      currency,
      orders: paidOrders,
      charges,
      returned: sum((o) => of(o.id).filter((p) => p.surplus).length),
      shop,
      ledger: booked,
      provider,
      difference,
      ok: difference === 0 && mine.every((o) => counted(o) <= 1) && charges === paidOrders,
    };
  });
}
