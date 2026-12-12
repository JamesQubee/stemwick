import { afterAll, describe, expect, test } from "vitest";
import { audit } from "../src/lab/audit.ts";
import { scenarios, startRun, stepRun } from "../src/lab/scenarios.ts";
import { openShop } from "./shop.ts";

const shop = openShop();
afterAll(shop.close);

async function play(user: string, scenario: string) {
  let run = await startRun(shop.ctx, user, scenario);
  for (let i = 0; i < 200 && !run.finishedAt; i++) {
    run = await stepRun(shop.ctx, user, run.id);
    await new Promise((r) => setTimeout(r, 60));
  }
  return run;
}

describe("the payment lab", () => {
  test.concurrent.each(Object.keys(scenarios))("%s", async (scenario) => {
    const run = await play(shop.user(), scenario);
    expect({ notes: run.notes.filter((n) => n.code === "error"), checks: run.checks.filter((c) => !c.ok) }).toEqual({ notes: [], checks: [] });
    expect(run.passed).toBe(true);
    expect(run.audit.every((a) => a.difference === 0 && a.orders === a.charges)).toBe(true);
  });

  test("the audit notices a missing booking", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user);
    await shop.ctx.customer.payByCard(await shop.pay(user, order.id), "good");
    expect((await audit(shop.ctx, user))[0]).toMatchObject({ orders: 1, charges: 1, difference: 0, ok: true });
    await shop.sql`
      delete from ledger_lines where entry_id in (select id from ledger_entries where order_id = ${order.id})`;
    expect((await audit(shop.ctx, user))[0]).toMatchObject({ ledger: 0, difference: order.amount, ok: false });
  });

  test("two requests at once play a step once", async () => {
    const user = shop.user();
    const run = await startRun(shop.ctx, user, "partial_refund");
    await Promise.all([1, 2, 3].map(() => stepRun(shop.ctx, user, run.id)));
    const [n] = await shop.sql`select count(*)::int as n from orders where user_id = ${user}`;
    expect(n!.n).toBe(1);
  });
});
