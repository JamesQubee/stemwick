import { afterAll, describe, expect, test } from "vitest";
import { arm } from "../src/lab/faults.ts";
import { drain, receive, replay } from "../src/payments/inbox.ts";
import { refundPayment } from "../src/payments/refund.ts";
import { giveBack } from "../src/payments/settle.ts";
import { sweep } from "../src/payments/sweep.ts";
import { refresh } from "../src/payments/start.ts";
import { BadSignature } from "../src/providers/types.ts";
import { openShop } from "./shop.ts";

const shop = openShop();
afterAll(shop.close);
const { ctx, sql } = shop;

describe("paying by card", () => {
  test("a paid order is confirmed and booked once", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user);
    const p = await shop.pay(user, order.id);
    expect(p.state).toBe("created");
    expect(p.action?.type).toBe("sim_card");
    await ctx.customer.payByCard(p, "good");
    expect((await shop.payment(p.id)).state).toBe("paid");
    expect((await shop.orderNow(order.id)).status).toBe("confirmed");
    expect(await shop.balance(order.id)).toEqual({ "provider:stripe": order.amount, sales: -order.amount });
  });

  test("ten identical requests at once make one payment", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user);
    const key = shop.key();
    const all = await Promise.all(Array.from({ length: 10 }, () => shop.pay(user, order.id, "card", key)));
    expect(new Set(all.map((p) => p.id)).size).toBe(1);
    const [count] = await sql`select count(*)::int as n from sim_payments where meta ->> 'payment_id' = ${all[0]!.id}`;
    expect(count!.n).toBe(1);
  });

  test("a key cannot be reused for another order", async () => {
    const user = shop.user();
    const [a, b] = [await shop.bouquet(user), await shop.bouquet(user)];
    const key = shop.key();
    await shop.pay(user, a.id, "card", key);
    await expect(shop.pay(user, b.id, "card", key)).rejects.toMatchObject({ code: "key_reused" });
  });

  test("a declined card leaves the order open, the next try pays it", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user);
    const p = await shop.pay(user, order.id);
    await ctx.customer.payByCard(p, "declined");
    expect(await shop.payment(p.id)).toMatchObject({ state: "failed", error_code: "generic_decline" });
    expect((await shop.orderNow(order.id)).status).toBe("open");
    await ctx.customer.payByCard(p, "good");
    expect(await shop.payment(p.id)).toMatchObject({ state: "paid", error_code: null });
  });

  test("another visitor can neither see nor pay the order", async () => {
    const order = await shop.bouquet(shop.user());
    await expect(shop.pay(shop.user(), order.id)).rejects.toMatchObject({ status: 404 });
  });

  test("a closed order cannot be paid again", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user);
    await ctx.customer.payByCard(await shop.pay(user, order.id), "good");
    await expect(shop.pay(user, order.id)).rejects.toMatchObject({ code: "order_closed" });
  });

  test("switching the method closes the first attempt", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user);
    const first = await shop.pay(user, order.id, "card");
    const second = await shop.pay(user, order.id, "google_pay");
    expect((await shop.payment(first.id)).state).toBe("canceled");
    expect(second.id).not.toBe(first.id);
  });

  test("two payments for one order: one counts, the other goes back", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user);
    const a = await shop.pay(user, order.id, "card");
    const b = await shop.pay(user, order.id, "google_pay");
    // The bank lets the first one through although the shop has closed it.
    await sql`update sim_payments set status = 'pending' where ref = ${a.provider_ref}`;
    await Promise.all([ctx.customer.payByCard(a, "good"), ctx.customer.payByCard(b, "good")]);
    const [pa, pb] = [await shop.payment(a.id), await shop.payment(b.id)];
    expect(pa).toMatchObject({ surplus: true, state: "refunded" });
    expect(pb).toMatchObject({ surplus: false, state: "paid" });
    expect(await shop.balance(order.id)).toEqual({ "provider:stripe": order.amount, sales: -order.amount });
  });
});

describe("webhooks", () => {
  const signed = async (userId: string) => {
    const order = await shop.bouquet(userId);
    return shop.pay(userId, order.id);
  };

  test("a forged message is refused", async () => {
    const p = await signed(shop.user());
    const body = JSON.stringify({ id: "evt_x", type: "payment_intent.succeeded", ref: p.provider_ref, facts: { captured: 1 } });
    const forged = new Headers({ "stripe-signature": `t=1,v1=${"0".repeat(64)}` });
    await expect(receive(ctx, "stripe", forged, body)).rejects.toThrow(BadSignature);
    const res = await shop.app.request("/api/webhooks/stripe", { method: "POST", headers: forged, body });
    expect(res.status).toBe(400);
    expect((await shop.payment(p.id)).state).toBe("created");
  });

  test("a payOS message with a changed amount is refused", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user, "VN");
    const p = await shop.pay(user, order.id, "vietqr");
    const body = JSON.stringify({ code: "00", data: { paymentLinkId: p.provider_ref, amount: 1, reference: "x", code: "00" }, signature: "ab".repeat(32) });
    await expect(receive(ctx, "payos", new Headers(), body)).rejects.toThrow(BadSignature);
  });

  test("an invented YooKassa message cannot pay an order", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user, "RU");
    const p = await shop.pay(user, order.id, "sbp");
    const body = JSON.stringify({ type: "notification", event: "payment.succeeded", object: { id: p.provider_ref, status: "succeeded", paid: true } });
    await receive(ctx, "yookassa", new Headers(), body);
    expect((await shop.payment(p.id)).state).toBe("requires_action");
    // The real notification comes later and has the same id as the invented one. It must still count.
    await ctx.customer.payByQr(p);
    expect((await shop.payment(p.id)).state).toBe("paid");
  });

  test("a delayed webhook finds nothing left to do", async () => {
    const user = shop.user();
    const p = await signed(user);
    await arm(ctx, user, "delay_webhook", 1_500, 3);
    await ctx.customer.payByCard(p, "good");
    expect((await shop.payment(p.id)).state).toBe("created");
    expect((await refresh(ctx, user, p.id, 0)).state).toBe("paid");
    await new Promise((r) => setTimeout(r, 1_600));
    expect(await drain(ctx, user)).toBe(1);
    expect(await shop.balance(p.order_id)).toMatchObject({ sales: -p.amount });
  });

  test("repeats and a replay in reverse change nothing", async () => {
    const user = shop.user();
    const p = await signed(user);
    await arm(ctx, user, "repeat_webhook", 4, 5);
    await ctx.customer.payByCard(p, "declined");
    await ctx.customer.payByCard(p, "good");
    await refundPayment(ctx, user, p.id, { amount: 500, reason: "x", requestKey: shop.key() });
    const before = await shop.payment(p.id);
    expect(before.state).toBe("partially_refunded");
    expect(await replay(ctx, p.id)).toBe(2);
    const after = await shop.payment(p.id);
    expect(after.facts).toEqual(before.facts);
    const [row] = await sql`select max(deliveries) as most, count(*)::int as n from webhook_inbox where provider_ref = ${p.provider_ref}`;
    expect(row).toMatchObject({ most: 5, n: 2 });
  });

  test("a message that fails is tried again later", async () => {
    const user = shop.user();
    const p = await signed(user);
    const { look } = ctx.providers.stripe;
    const read = ctx.providers.stripe.read;
    ctx.providers.stripe.read = async () => {
      throw new Error("provider is down");
    };
    await ctx.customer.payByCard(p, "good");
    ctx.providers.stripe.read = read;
    expect(look).toBe(ctx.providers.stripe.look);
    expect((await shop.payment(p.id)).state).toBe("created");
    const [row] = await sql`select attempts, outcome, processed_at from webhook_inbox where provider_ref = ${p.provider_ref}`;
    expect(row).toMatchObject({ attempts: 1, outcome: "error: provider is down", processed_at: null });
    await sql`update webhook_inbox set process_after = now() where provider_ref = ${p.provider_ref}`;
    await drain(ctx, user);
    expect((await shop.payment(p.id)).state).toBe("paid");
  });
});

describe("refunds", () => {
  const paid = async () => {
    const user = shop.user();
    const order = await shop.bouquet(user);
    const p = await shop.pay(user, order.id);
    await ctx.customer.payByCard(p, "good");
    return { user, order, p };
  };

  test("part by part, never more than was paid", async () => {
    const { user, order, p } = await paid();
    const back = (amount: number) => refundPayment(ctx, user, p.id, { amount, reason: "x", requestKey: shop.key() });
    expect((await back(700)).state).toBe("partially_refunded");
    await expect(back(order.amount)).rejects.toMatchObject({ code: "refund_too_large", detail: { left: order.amount - 700 } });
    expect((await back(order.amount - 700)).state).toBe("refunded");
    expect((await shop.orderNow(order.id)).status).toBe("refunded");
    expect(await shop.balance(order.id)).toEqual({});
  });

  test("twelve quick taps give the money back once", async () => {
    const { user, order, p } = await paid();
    const requestKey = shop.key();
    await Promise.all(Array.from({ length: 12 }, () => refundPayment(ctx, user, p.id, { amount: 650, reason: "x", requestKey })));
    expect(shop.facts(await shop.payment(p.id)).refunded).toBe(650);
    expect(await shop.balance(order.id)).toMatchObject({ sales: -(order.amount - 650) });
  });

  test("different refunds at the same time cannot exceed the payment", async () => {
    const { user, order, p } = await paid();
    const half = Math.ceil(order.amount / 2) + 1;
    const results = await Promise.allSettled([1, 2, 3].map(() => refundPayment(ctx, user, p.id, { amount: half, reason: "x", requestKey: shop.key() })));
    expect(results.filter((r) => r.status === "fulfilled")).toHaveLength(1);
    expect(shop.facts(await shop.payment(p.id)).refunded).toBe(half);
  });

  test("after a timeout the same request finishes the refund", async () => {
    const { user, p } = await paid();
    const { refund } = ctx.providers.stripe;
    const requestKey = shop.key();
    const ask = () => refundPayment(ctx, user, p.id, { amount: 500, reason: "x", requestKey });
    ctx.providers.stripe.refund = async (...args) => {
      await refund(...args);
      throw new Error("timeout");
    };
    await expect(ask()).rejects.toThrow("timeout");
    ctx.providers.stripe.refund = refund;
    await ask();
    expect(shop.facts(await shop.payment(p.id)).refunded).toBe(500);
  });
});

describe("local methods", () => {
  test.each([
    ["RU", "sbp", "yookassa"],
    ["VN", "vietqr", "payos"],
  ] as const)("%s: a QR payment confirms the order and can be refunded", async (region, method, provider) => {
    const user = shop.user();
    const order = await shop.bouquet(user, region);
    const p = await shop.pay(user, order.id, method);
    expect(p).toMatchObject({ provider, state: "requires_action", action: { type: "qr", simulated: true } });
    await ctx.customer.payByQr(p);
    expect((await shop.payment(p.id)).state).toBe("paid");
    const after = await refundPayment(ctx, user, p.id, { reason: "x", requestKey: shop.key() });
    expect(after.state).toBe("refunded");
    expect(await shop.balance(order.id)).toEqual({});
  });

  test("a refused SBP payment can be tried again", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user, "RU");
    const p = await shop.pay(user, order.id, "sbp");
    await ctx.customer.refuseQr(p);
    expect(await shop.payment(p.id)).toMatchObject({ state: "failed", error_code: "insufficient_funds" });
    const again = await shop.pay(user, order.id, "sbp");
    await ctx.customer.payByQr(again);
    expect((await shop.orderNow(order.id)).status).toBe("confirmed");
  });

  test("money that arrives after the code has expired goes back", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user, "VN");
    const p = await shop.pay(user, order.id, "vietqr");
    await ctx.customer.letQrExpire(p);
    expect((await refresh(ctx, user, p.id, 0)).state).toBe("expired");
    await ctx.customer.payByQr(p, true);
    expect(await shop.payment(p.id)).toMatchObject({ state: "refunded", surplus: true });
    expect((await shop.orderNow(order.id)).status).toBe("open");
    expect(await shop.balance(order.id)).toEqual({});
  });

  test("a crash before the return is repaired by the sweep", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user, "VN");
    const p = await shop.pay(user, order.id, "vietqr");
    await ctx.customer.letQrExpire(p);
    await refresh(ctx, user, p.id, 0);
    const { refund } = ctx.providers.payos;
    ctx.providers.payos.refund = async () => {
      throw new Error("server died");
    };
    await ctx.customer.payByQr(p, true);
    ctx.providers.payos.refund = refund;
    expect(await shop.payment(p.id)).toMatchObject({ state: "paid", surplus: true });
    await sql`update payments set updated_at = now() - interval '1 minute', checked_at = null where id = ${p.id}`;
    expect((await sweep(ctx, user)).done).toBeGreaterThan(0);
    expect((await giveBack(ctx, await shop.payment(p.id))).state).toBe("refunded");
    expect(shop.facts(await shop.payment(p.id)).refunded).toBe(order.amount);
  });

  test("methods depend on the region and the kind of order", async () => {
    const user = shop.user();
    const ru = await shop.bouquet(user, "RU");
    await expect(shop.pay(user, ru.id, "card")).rejects.toMatchObject({ code: "method_unavailable" });
  });
});
