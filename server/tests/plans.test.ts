import { afterAll, describe, expect, test } from "vitest";
import type { PlanRow } from "../src/billing/types.ts";
import { drain } from "../src/payments/inbox.ts";
import { changePlan, findPlan, jumpToNextCharge, payOverdue, useCard } from "../src/plans.ts";
import { openShop } from "./shop.ts";

const shop = openShop();
afterAll(shop.close);
const { ctx, sql } = shop;
const week = 7 * 86_400_000;

async function subscribed(): Promise<{ user: string; plan: PlanRow }> {
  const user = shop.user();
  const order = await shop.order(user, { kind: "plan", region: "EU", size: "m", everyWeeks: 1 });
  await ctx.customer.payByCard(await shop.pay(user, order.id), "good");
  const [row] = await sql<PlanRow[]>`select * from subscriptions where order_id = ${order.id}`;
  return { user, plan: row! };
}

const invoices = (plan: PlanRow) => sql<{ status: string; attempts: number }[]>`
  select status, attempts from subscription_invoices where subscription_id = ${plan.id} order by at, id`;

describe("weekly flowers", () => {
  test("paying the first bill starts the plan", async () => {
    const { plan } = await subscribed();
    expect(plan).toMatchObject({ status: "active", card_label: "visa 4242" });
    expect(await shop.balance(plan.order_id)).toEqual({ "provider:stripe": 3400, subscriptions: -3400 });
  });

  test("changing the way to pay keeps one subscription", async () => {
    const user = shop.user();
    const order = await shop.order(user, { kind: "plan", region: "EU", size: "s", everyWeeks: 2 });
    const card = await shop.pay(user, order.id, "card");
    const apple = await shop.pay(user, order.id, "apple_pay");
    expect(apple).toMatchObject({ id: card.id, method: "apple_pay" });
  });

  test("a week later the card is charged and booked once", async () => {
    const { user, plan } = await subscribed();
    await jumpToNextCharge(ctx, plan);
    await sql`update webhook_inbox set processed_at = null, process_after = now() where user_id = ${user} and type = 'invoice.paid'`;
    expect(await drain(ctx, user)).toBe(2);
    expect(await shop.balance(plan.order_id)).toEqual({ "provider:stripe": 6800, subscriptions: -6800 });
    expect(await ctx.billing.renewalsPaid(plan)).toBe(3400);
  });

  test("a failed renewal keeps the plan and a new card repairs it", async () => {
    const { user, plan } = await subscribed();
    await useCard(ctx, plan, "declining");
    await jumpToNextCharge(ctx, plan);
    const late = await findPlan(ctx, user, plan.id);
    expect(late.status).toBe("past_due");
    expect(await ctx.billing.overdue(late)).toMatchObject({ amount: 3400 });
    await payOverdue(ctx, late);
    expect((await findPlan(ctx, user, plan.id)).status).toBe("past_due");
    await useCard(ctx, late, "good");
    await payOverdue(ctx, late);
    expect((await findPlan(ctx, user, plan.id)).status).toBe("active");
    expect(await ctx.billing.overdue(late)).toBeNull();
    expect((await invoices(plan)).map((i) => i.status)).toEqual(["paid", "paid"]);
    expect(await shop.balance(plan.order_id)).toEqual({ "provider:stripe": 6800, subscriptions: -6800 });
  });

  test("skipping moves the next charge by one delivery", async () => {
    const { plan } = await subscribed();
    const after = await changePlan(ctx, plan, "skip");
    expect(after.skip_next).toBe(true);
    expect(after.period_end!.getTime() - plan.period_end!.getTime()).toBe(week);
    await expect(changePlan(ctx, plan, "skip")).rejects.toMatchObject({ code: "cannot_skip" });
  });

  test("a paused plan is not charged, a canceled one is over", async () => {
    const { user, plan } = await subscribed();
    await changePlan(ctx, plan, "pause");
    await jumpToNextCharge(ctx, plan);
    expect(await shop.balance(plan.order_id)).toMatchObject({ subscriptions: -3400 });
    await changePlan(ctx, plan, "resume");
    await changePlan(ctx, plan, "cancel");
    expect((await findPlan(ctx, user, plan.id)).status).toBe("canceled");
    await expect(jumpToNextCharge(ctx, plan)).rejects.toMatchObject({ code: "plan_not_running" });
  });

  test("no plans where cards cannot renew", async () => {
    await expect(shop.order(shop.user(), { kind: "plan", region: "RU", size: "m", everyWeeks: 1 })).rejects.toMatchObject({ code: "not_for_sale_here" });
  });
});
