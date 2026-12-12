// What is left behind when something is lost or stops halfway: every case here once went wrong.
import { afterAll, describe, expect, test, vi } from "vitest";
import type { PlanRow } from "../src/billing/types.ts";
import { cancelBooking, holdSeat, timetable } from "../src/classes.ts";
import { audit } from "../src/lab/audit.ts";
import { arm } from "../src/lab/faults.ts";
import { drain, receive } from "../src/payments/inbox.ts";
import { refundPayment } from "../src/payments/refund.ts";
import type { PaymentRow, ProviderName } from "../src/payments/rows.ts";
import { cancelPayment } from "../src/payments/start.ts";
import { sweep } from "../src/payments/sweep.ts";
import { changePlan, findPlan, jumpToNextCharge, payOverdue, refreshPlan, useCard } from "../src/plans.ts";
import { ProviderRefusal } from "../src/providers/types.ts";
import { openShop } from "./shop.ts";

const shop = openShop();
afterAll(shop.close);
const { ctx, sql } = shop;

/** The provider does what it is asked, but the answer never comes back. */
async function losing<T>(name: ProviderName, call: "refund" | "cancel", work: () => Promise<T>): Promise<void> {
  const real = ctx.providers[name][call] as (...args: unknown[]) => Promise<unknown>;
  (ctx.providers[name] as any)[call] = async (...args: unknown[]) => {
    await real(...args);
    throw new Error("timeout");
  };
  try {
    await expect(work()).rejects.toThrow("timeout");
  } finally {
    (ctx.providers[name] as any)[call] = real;
  }
}

async function paid(user: string) {
  const order = await shop.bouquet(user);
  const p = await shop.pay(user, order.id);
  await ctx.customer.payByCard(p, "good");
  return { order, payment: await shop.payment(p.id) };
}
const later = (seconds: number) => sql`update refunds set tried_at = tried_at - ${`${seconds} seconds`}::interval where state = 'pending'`;
const agreed = async (user: string) => {
  const books = await audit(ctx, user);
  expect(books.map((b) => ({ ok: b.ok, difference: b.difference }))).toEqual(books.map(() => ({ ok: true, difference: 0 })));
  return books[0]!;
};

describe("a refund without an answer", () => {
  test("pressing again later, with a new key, finishes the same refund", async () => {
    const user = shop.user();
    const { order, payment } = await paid(user);
    const all = () => refundPayment(ctx, user, payment.id, { reason: "wilted", requestKey: shop.key() });
    await losing("stripe", "refund", all);
    await later(10);
    const after = await all();
    expect(shop.facts(after).refunded).toBe(order.amount);
    expect(await sql`select state from refunds where payment_id = ${payment.id}`).toEqual([{ state: "succeeded" }]);
    await agreed(user);
  });

  test("the sweep finishes it when nobody presses", async () => {
    const user = shop.user();
    const { payment } = await paid(user);
    await losing("stripe", "refund", () => refundPayment(ctx, user, payment.id, { amount: 500, reason: "wilted", requestKey: shop.key() }));
    await later(60);
    await sweep(ctx, user);
    expect(shop.facts(await shop.payment(payment.id)).refunded).toBe(500);
    const rest = await refundPayment(ctx, user, payment.id, { reason: "wrong", requestKey: shop.key() });
    expect(rest.state).toBe("refunded");
    await agreed(user);
  });

  test("each stem can be returned as often as it was sold", async () => {
    const user = shop.user();
    const { payment } = await paid(user);
    const line = { item: "stem:eucalyptus", qty: 2 };
    const one = () => refundPayment(ctx, user, payment.id, { amount: 260, reason: "wilted", line, requestKey: shop.key() });
    await one();
    await one();
    await expect(one()).rejects.toMatchObject({ code: "already_refunded" });
  });
});

describe("a webhook that never comes", () => {
  test("paid by code and never looked at again: the sweep finds the money", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user, "RU");
    const p = await shop.pay(user, order.id, "sbp");
    await arm(ctx, user, "lose_webhook");
    await ctx.customer.payByQr(p);
    expect((await shop.payment(p.id)).state).toBe("requires_action");
    await sql`update payments set created_at = now() - interval '2 hours', checked_at = null where id = ${p.id}`;
    await sweep(ctx, user);
    expect((await shop.orderNow(order.id)).status).toBe("confirmed");
    await agreed(user);
  });

  test("paid after the code expired: found and returned", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user, "VN");
    const p = await shop.pay(user, order.id, "vietqr");
    await ctx.customer.letQrExpire(p);
    await sql`update payments set created_at = now() - interval '1 hour', checked_at = null where id = ${p.id}`;
    await sweep(ctx, user);
    expect((await shop.payment(p.id)).state).toBe("expired");
    await arm(ctx, user, "lose_webhook");
    await ctx.customer.payByQr(p, true);
    await sql`update payments set checked_at = now() - interval '1 hour' where id = ${p.id}`;
    await sweep(ctx, user);
    expect(await shop.payment(p.id)).toMatchObject({ state: "refunded", surplus: true });
    await agreed(user);
  });

  test("a renewal: the bills are compared and the week is booked once", async () => {
    const user = shop.user();
    const plan = await subscribed(user);
    await arm(ctx, user, "lose_webhook");
    await jumpToNextCharge(ctx, plan);
    expect((await audit(ctx, user))[0]!.difference).toBe(3400);
    await Promise.all([1, 2, 3].map(async () => refreshPlan(ctx, await findPlan(ctx, user, plan.id))));
    expect(await shop.balance(plan.order_id)).toEqual({ "provider:stripe": 6800, subscriptions: -6800 });
    const told = await sql`select source from payment_events where user_id = ${user} and type = 'plan.renewed'`;
    expect(told).toEqual([{ source: "server" }]);
    await agreed(user);
  });

  test("a message given up after many errors is followed when it is sent again", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user);
    const p = await shop.pay(user, order.id);
    const { read, verify } = ctx.providers.stripe;
    ctx.providers.stripe.read = async () => Promise.reject(new Error("a bug of ours"));
    await ctx.customer.payByCard(p, "good");
    ctx.providers.stripe.read = read;
    const [m] = await sql<{ event_id: string; type: string; payload: unknown }[]>`
      update webhook_inbox set attempts = 8, processed_at = now() where provider_ref = ${p.provider_ref} returning *`;
    expect(await drain(ctx, user)).toBe(0);
    ctx.providers.stripe.verify = async () => ({ id: m!.event_id, type: m!.type, ref: p.provider_ref, payload: m!.payload });
    await receive(ctx, "stripe", new Headers(), "");
    ctx.providers.stripe.verify = verify;
    expect((await shop.payment(p.id)).state).toBe("paid");
  });
});

describe("another way to pay, although the first one was paid", () => {
  for (const [region, method] of [["RU", "sbp"], ["VN", "vietqr"]] as const) {
    test(`${method}: giving up shows that it is paid, and nobody is charged twice`, async () => {
      const user = shop.user();
      const order = await shop.bouquet(user, region);
      const p = await shop.pay(user, order.id, method);
      await arm(ctx, user, "lose_webhook");
      await ctx.customer.payByQr(p);
      expect((await cancelPayment(ctx, await shop.payment(p.id))).state).toBe("paid");
      expect((await shop.orderNow(order.id)).status).toBe("confirmed");
      await agreed(user);
    });

    test(`${method}: a second attempt stops instead of taking the money again`, async () => {
      const user = shop.user();
      const order = await shop.bouquet(user, region);
      const p = await shop.pay(user, order.id, method);
      await arm(ctx, user, "lose_webhook");
      await ctx.customer.payByQr(p);
      await expect(shop.pay(user, order.id, method)).rejects.toMatchObject({ code: "order_closed" });
      const open = await sql<PaymentRow[]>`select * from payments where order_id = ${order.id} and state not in ('paid', 'canceled')`;
      expect(open).toHaveLength(0);
      await agreed(user);
    });
  }
});

describe("deposits", () => {
  async function booked(user: string) {
    const session = (await timetable(ctx, user))[0]!;
    const seat = session.seats.find((s) => s.state === "free")!.seat;
    await holdSeat(ctx, user, session.id, seat);
    const order = await shop.order(user, { kind: "class", region: "EU", sessionId: session.id, seat });
    const p = await shop.pay(user, order.id);
    await ctx.customer.payByCard(p, "good");
    return { order, payment: await shop.payment(p.id) };
  }
  const startsIn = (orderId: string, hours: number) => sql`
    update orders set detail = jsonb_set(detail, '{startsAt}', to_jsonb(now() + ${`${hours} hours`}::interval)) where id = ${orderId}`;

  test("a held deposit cannot be released by closing the payment", async () => {
    const user = shop.user();
    const { order, payment } = await booked(user);
    await startsIn(order.id, 2);
    expect((await cancelPayment(ctx, payment)).state).toBe("authorized");
    expect((await shop.orderNow(order.id)).status).toBe("confirmed");
    expect(await cancelBooking(ctx, await shop.orderNow(order.id), shop.key())).toBe("kept");
    expect(await agreed(user)).toMatchObject({ orders: 1, charges: 1 });
  });

  test("a booking canceled in time leaves orders and charges equal", async () => {
    const user = shop.user();
    const { order } = await booked(user);
    expect(await cancelBooking(ctx, await shop.orderNow(order.id), shop.key())).toBe("returned");
    expect(await agreed(user)).toMatchObject({ orders: 0, charges: 0 });
  });

  test("when the class begins the hold becomes a charge", async () => {
    const user = shop.user();
    const { order, payment } = await booked(user);
    await startsIn(order.id, -1);
    await sweep(ctx, user);
    expect(await shop.payment(payment.id)).toMatchObject({ state: "paid" });
    expect((await shop.orderNow(order.id)).status).toBe("confirmed");
    await agreed(user);
  });

  test("every class begins before the bank lets the hold go", async () => {
    for (const zone of [-720, 0, 840]) {
      for (const s of await timetable(ctx, shop.user(), zone)) {
        expect(s.startsAt.getTime() - Date.now()).toBeLessThan(6.5 * 86_400_000);
        expect(s.startsAt.getTime() - Date.now()).toBeGreaterThan(86_400_000 / 2);
      }
    }
  });
});

async function subscribed(user: string): Promise<PlanRow> {
  const order = await shop.order(user, { kind: "plan", region: "EU", size: "m", everyWeeks: 1 });
  await ctx.customer.payByCard(await shop.pay(user, order.id), "good");
  const [row] = await sql<PlanRow[]>`select * from subscriptions where order_id = ${order.id}`;
  return row!;
}

describe("plans", () => {
  test("three jumps at once charge one week", async () => {
    const user = shop.user();
    const plan = await subscribed(user);
    await Promise.all([1, 2, 3].map(() => jumpToNextCharge(ctx, plan)));
    expect(await ctx.billing.renewalsPaid(plan)).toBe(3400);
    await agreed(user);
  });

  test("a canceled plan is not brought back by paying its old bill", async () => {
    const user = shop.user();
    const plan = await subscribed(user);
    await useCard(ctx, plan, "declining");
    await jumpToNextCharge(ctx, plan);
    const canceled = await changePlan(ctx, await findPlan(ctx, user, plan.id), "cancel");
    await useCard(ctx, plan, "good").catch(() => {});
    await expect(payOverdue(ctx, canceled)).rejects.toMatchObject({ code: "plan_not_running" });
    expect(await ctx.billing.renewalsPaid(plan)).toBe(0);
  });
});

describe("strangers and bad luck", () => {
  test("invented notifications are not kept", async () => {
    const [before] = await sql<{ n: number }[]>`select count(*)::int as n from webhook_inbox`;
    for (const object of [{ id: "no-such", junk: "x".repeat(50_000) }, { id: "other" }]) {
      const body = JSON.stringify({ type: "notification", event: "payment.succeeded", object });
      expect((await shop.app.request("/api/webhooks/yookassa", { method: "POST", body })).status).toBe(200);
    }
    const body = JSON.stringify({ type: "notification", event: "made.up", object: { id: "x" } });
    expect((await shop.app.request("/api/webhooks/yookassa", { method: "POST", body })).status).toBe(400);
    const [after] = await sql<{ n: number }[]>`select count(*)::int as n from webhook_inbox`;
    expect(after!.n).toBe(before!.n);
  });

  test("one payment that cannot be returned does not hold up the others", async () => {
    const quiet = vi.spyOn(console, "error").mockImplementation(() => {});
    const late = async () => {
      const user = shop.user();
      const order = await shop.bouquet(user, "VN");
      const p = await shop.pay(user, order.id, "vietqr");
      await ctx.customer.letQrExpire(p);
      await sql`update payments set created_at = now() - interval '1 hour', checked_at = null where id = ${p.id}`;
      await sweep(ctx, user);
      const { refund } = ctx.providers.payos;
      ctx.providers.payos.refund = async () => Promise.reject(new Error("server died"));
      await ctx.customer.payByQr(p, true);
      ctx.providers.payos.refund = refund;
      await sql`update payments set updated_at = now() - interval '1 minute', checked_at = null where id = ${p.id}`;
      return p;
    };
    const stuck = await late();
    const fine = await late();
    const { refund } = ctx.providers.payos;
    ctx.providers.payos.refund = async (ref, ...rest) => {
      if (ref === stuck.provider_ref) throw new ProviderRefusal("account_closed", "no such account");
      return refund(ref, ...rest);
    };
    const result = await sweep(ctx);
    ctx.providers.payos.refund = refund;
    quiet.mockRestore();
    expect(result.failed).toBeGreaterThan(0);
    expect((await shop.payment(fine.id)).state).toBe("refunded");
    expect((await shop.payment(stuck.id)).state).toBe("paid");
  });

  test("nobody can refuse a VietQR code, so it stays payable", async () => {
    const user = shop.user();
    const order = await shop.bouquet(user, "VN");
    const p = await shop.pay(user, order.id, "vietqr");
    expect(await ctx.customer.refuseQr(p)).toBe(false);
    await ctx.customer.payByQr(p);
    expect((await shop.orderNow(order.id)).status).toBe("confirmed");
  });

  test("a delivery in the past is not accepted", async () => {
    const user = shop.user();
    const wanted = { kind: "shop", region: "EU", stems: [{ item: "stem:peony", qty: 1 }], wrap: "kraft", ribbon: "raspberry", note: "" } as const;
    for (const slot of ["2001-01-01T10", "2026-13-40T10", "2027-01-05T99"]) {
      await expect(shop.order(user, { ...wanted, stems: [...wanted.stems], slot })).rejects.toMatchObject({ code: "slot_gone" });
    }
  });
});
