// A shop with a real database and simulated payment companies, plus shortcuts for the tests.
import { makeApp } from "../src/app.ts";
import { connect } from "../src/db.ts";
import { createOrder, quote, slotIn, type Wanted } from "../src/orders.ts";
import { parseFacts } from "../src/payments/facts.ts";
import type { Method, OrderRow, PaymentRow, Region } from "../src/payments/rows.ts";
import { startPayment } from "../src/payments/start.ts";
import { wire } from "../src/wiring.ts";

export function openShop() {
  const sql = connect(process.env.DATABASE_URL, 12);
  const ctx = wire(sql, { stripeSimulated: true });
  const app = makeApp(ctx);
  const user = () => crypto.randomUUID();
  const key = () => crypto.randomUUID() as string;

  return {
    sql,
    ctx,
    app,
    user,
    key,
    close: () => sql.end(),

    async order(userId: string, wanted: Wanted): Promise<OrderRow> {
      const { amount } = await quote(ctx, userId, wanted);
      return createOrder(ctx, userId, { ...wanted, expected: amount } as never);
    },
    bouquet(userId: string, region: Region = "EU") {
      return this.order(userId, {
        kind: "shop",
        region,
        stems: [{ item: "stem:peony", qty: 3 }, { item: "stem:eucalyptus", qty: 2 }],
        wrap: "kraft",
        ribbon: "raspberry",
        note: "",
        slot: slotIn(2),
      });
    },
    pay: (userId: string, orderId: string, method: Method = "card", requestKey = key()) =>
      startPayment(ctx, userId, orderId, method, requestKey),
    async payment(id: string): Promise<PaymentRow> {
      const [p] = await sql<PaymentRow[]>`select * from payments where id = ${id}`;
      return p!;
    },
    async orderNow(id: string): Promise<OrderRow> {
      const [o] = await sql<OrderRow[]>`select * from orders where id = ${id}`;
      return o!;
    },
    async balance(orderId: string): Promise<Record<string, number>> {
      const rows = await sql<{ account: string; amount: number }[]>`
        select l.account, sum(l.amount)::bigint as amount from ledger_lines l join ledger_entries e on e.id = l.entry_id
        where e.order_id = ${orderId} group by 1`;
      return Object.fromEntries(rows.filter((r) => r.amount !== 0).map((r) => [r.account, r.amount]));
    },
    facts: (p: PaymentRow) => parseFacts(p.facts),
  };
}
