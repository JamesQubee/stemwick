import { afterAll, describe, expect, test } from "vitest";
import { openShop } from "./shop.ts";

const shop = openShop();
afterAll(shop.close);
const { sql, ctx } = shop;

type Person = { sub: string } | null;

/** Runs a query the way a Supabase client would: as a limited role with the caller's token. */
async function as(person: Person, query: string): Promise<Record<string, unknown>[]> {
  return (await sql.begin(async (tx) => {
    await tx`select set_config('request.jwt.claims', ${JSON.stringify(person ?? {})}, true)`;
    await tx.unsafe(`set local role ${person ? "authenticated" : "anon"}`);
    return tx.unsafe(query);
  })) as Record<string, unknown>[];
}

describe("row level security", () => {
  test("a visitor reads only their own payments", async () => {
    const [a, b] = [shop.user(), shop.user()];
    const order = await shop.bouquet(a);
    await ctx.customer.payByCard(await shop.pay(a, order.id), "good");
    for (const table of ["orders", "payments", "payment_events"]) {
      expect((await as({ sub: a }, `select * from ${table}`)).length, table).toBeGreaterThan(0);
      expect(await as({ sub: b }, `select * from ${table}`), table).toHaveLength(0);
    }
  });

  test("nobody can write, not even to their own order", async () => {
    const a = shop.user();
    const order = await shop.bouquet(a);
    for (const query of [
      `update orders set status = 'confirmed' where id = '${order.id}'`,
      `update payments set state = 'paid'`,
      `insert into orders (user_id, kind, region, currency, amount) values ('${a}', 'shop', 'EU', 'EUR', 1)`,
      `delete from payment_events`,
    ]) {
      await expect(as({ sub: a }, query), query).rejects.toThrow(/permission denied/);
    }
  });

  test("the insides are closed to clients", async () => {
    const a = shop.user();
    for (const table of ["ledger_entries", "ledger_lines", "webhook_inbox", "lab_faults", "sim_payments", "sim_subscriptions", "usage_limits"]) {
      await expect(as({ sub: a }, `select * from ${table}`), table).rejects.toThrow(/permission denied/);
    }
  });

  test("every table has row level security switched on", async () => {
    const open = await sql`
      select relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity`;
    expect(open).toHaveLength(0);
  });

  test("prices are public", async () => {
    expect((await as(null, "select * from prices")).length).toBeGreaterThan(20);
    await expect(as(null, "select * from orders")).rejects.toThrow(/permission denied/);
  });
});

describe("the ledger", () => {
  test("refuses an entry that does not balance", async () => {
    const bad = sql.begin(async (tx) => {
      const [e] = await tx`insert into ledger_entries (key, user_id, kind) values (${shop.key()}, ${shop.user()}, 'charge') returning id`;
      await tx`insert into ledger_lines (entry_id, account, currency, amount) values (${e!.id}, 'sales', 'EUR', 5)`;
    });
    await expect(bad).rejects.toThrow(/does not balance/);
  });

  test("cannot be rewritten", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user);
    await ctx.customer.payByCard(await shop.pay(user, order.id), "good");
    await expect(sql`update ledger_lines set amount = 1 where amount > 0`).rejects.toThrow(/append-only/);
  });

  test("the books of the whole shop sum to zero", async () => {
    const rows = await sql<{ sum: number }[]>`select sum(amount)::bigint as sum from ledger_lines group by currency`;
    expect(rows.every((r) => r.sum === 0)).toBe(true);
  });
});
