import { afterAll, describe, expect, test } from "vitest";
import { cancelBooking, holdSeat, timetable } from "../src/classes.ts";
import { openShop } from "./shop.ts";

const shop = openShop();
afterAll(shop.close);
const { ctx, sql } = shop;

async function freeSeat(user: string) {
  const sessions = await timetable(ctx, user);
  const session = sessions[0]!;
  return { session, seat: session.seats.find((s) => s.state === "free")!.seat };
}

async function booked(method: "card" | "sbp" = "card") {
  const user = shop.user();
  const { session, seat } = await freeSeat(user);
  await holdSeat(ctx, user, session.id, seat);
  const order = await shop.order(user, { kind: "class", region: method === "sbp" ? "RU" : "EU", sessionId: session.id, seat });
  const p = await shop.pay(user, order.id, method);
  if (method === "sbp") await ctx.customer.payByQr(p);
  else await ctx.customer.payByCard(p, "good");
  return { user, session, seat, order, p: await shop.payment(p.id) };
}

describe("seats", () => {
  test("of forty people pressing at once exactly one gets the seat", async () => {
    const user = shop.user();
    const { session, seat } = await freeSeat(user);
    const people = Array.from({ length: 40 }, (_, i) => `guest:${i}`);
    const results = await Promise.allSettled(people.map((who) => holdSeat(ctx, user, session.id, seat, who)));
    expect(results.filter((r) => r.status === "fulfilled")).toHaveLength(1);
  });

  test("a hold runs out and the seat is free again", async () => {
    const user = shop.user();
    const { session, seat } = await freeSeat(user);
    await holdSeat(ctx, user, session.id, seat, "guest:Slow");
    await expect(holdSeat(ctx, user, session.id, seat)).rejects.toMatchObject({ code: "seat_taken" });
    await sql`update seats set hold_until = now() - interval '1 second' where session_id = ${session.id} and seat = ${seat}`;
    await holdSeat(ctx, user, session.id, seat);
  });

  test("without a hold there is no booking", async () => {
    const user = shop.user();
    const { session, seat } = await freeSeat(user);
    await expect(shop.order(user, { kind: "class", region: "EU", sessionId: session.id, seat })).rejects.toMatchObject({ code: "seat_not_held" });
  });

  test("paid after the hold ran out and the seat was sold: the deposit is released", async () => {
    const user = shop.user();
    const { session, seat } = await freeSeat(user);
    await holdSeat(ctx, user, session.id, seat);
    const order = await shop.order(user, { kind: "class", region: "EU", sessionId: session.id, seat });
    const p = await shop.pay(user, order.id);
    await sql`update seats set hold_until = now() - interval '1 second' where session_id = ${session.id} and seat = ${seat}`;
    await holdSeat(ctx, user, session.id, seat, "guest:Faster");
    await ctx.customer.payByCard(p, "good");
    expect(await shop.payment(p.id)).toMatchObject({ surplus: true, state: "canceled" });
    expect((await shop.orderNow(order.id)).status).toBe("open");
  });
});

describe("deposits", () => {
  test("a card deposit is held, not taken", async () => {
    const { p, order } = await booked();
    expect(p.state).toBe("authorized");
    expect((await shop.orderNow(order.id)).status).toBe("confirmed");
    expect(await shop.balance(order.id)).toEqual({});
  });

  test("an early cancellation releases it and frees the seat", async () => {
    const { user, order, p, session, seat } = await booked();
    expect(await cancelBooking(ctx, await shop.orderNow(order.id), shop.key())).toBe("returned");
    expect((await shop.payment(p.id)).state).toBe("canceled");
    const now = (await timetable(ctx, user)).find((s) => s.id === session.id)!;
    expect(now.seats.find((s) => s.seat === seat)!.state).toBe("free");
  });

  test("a late cancellation keeps it", async () => {
    const { order, p } = await booked();
    const late = await shop.orderNow(order.id);
    late.detail.startsAt = new Date(Date.now() + 3_600_000).toISOString();
    expect(await cancelBooking(ctx, late, shop.key())).toBe("kept");
    expect((await shop.payment(p.id)).state).toBe("paid");
    expect(await shop.balance(order.id)).toEqual({ "provider:stripe": order.amount, deposits: -order.amount });
    expect((await shop.orderNow(order.id)).status).toBe("canceled");
  });

  test("SBP has no holds: the deposit is taken and returned", async () => {
    const { order, p } = await booked("sbp");
    expect(p.state).toBe("paid");
    expect(await cancelBooking(ctx, await shop.orderNow(order.id), shop.key())).toBe("returned");
    expect((await shop.payment(p.id)).state).toBe("refunded");
    expect(await shop.balance(order.id)).toEqual({});
  });
});
