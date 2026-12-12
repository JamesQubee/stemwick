// Flower classes: a timetable, seats around a table, ten-minute holds and deposits.
import type { Context } from "./context.ts";
import { ApiError } from "./errors.ts";
import { parseFacts } from "./payments/facts.ts";
import { refundPayment } from "./payments/refund.ts";
import type { OrderRow, PaymentRow } from "./payments/rows.ts";
import { learn } from "./payments/settle.ts";

export const holdMinutes = 10;
export const freeCancelHours = 24;

export type SeatView = { seat: number; state: "free" | "taken" | "held" | "mine" | "booked"; guest?: string; holdUntil?: string };

const guests = ["Анна", "Minh", "Claire", "Олег", "Sofia", "Lan", "Марк", "Emma", "Дина", "Paul"];

/**
 * The first visit fills in a small timetable with a few seats already taken. [zone] is the visitor's
 * offset from UTC in minutes: every visitor has a workshop of their own, and it opens in their daytime.
 */
export async function ensureTimetable(ctx: Context, userId: string, zone = 180): Promise<void> {
  const [has] = await ctx.sql`select 1 from class_sessions where user_id = ${userId} and starts_at > now() + interval '1 day' limit 1`;
  if (has) return;
  const items = await ctx.sql<{ id: string; seats: number }[]>`
    select id, (data ->> 'seats')::int as seats from catalog_items where kind = 'class' order by sort`;
  const day = new Date();
  day.setUTCHours(0, 0, 0, 0);
  const plan = items.flatMap((item, i) =>
    // Within six days: a bank keeps a hold on a card for a week at most.
    [2 + i, 5].map((days, week) => ({
      item,
      at: new Date(day.getTime() + days * 86_400_000 + [18, 19, 12][i % 3]! * 3_600_000 - zone * 60_000),
      taken: week === 0 ? [2, 5, 3][i % 3]! : 1,
    })),
  );
  await ctx.sql.begin(async (tx) => {
    for (const [n, { item, at, taken }] of plan.entries()) {
      const [session] = await tx<{ id: string }[]>`
        insert into class_sessions (user_id, item_id, starts_at, seats) values (${userId}, ${item.id}, ${at}, ${item.seats})
        on conflict do nothing returning id`;
      if (!session) continue;
      const rows = Array.from({ length: item.seats }, (_, i) => ({
        session_id: session.id,
        seat: i + 1,
        user_id: userId,
        // Spread the guests around the table instead of filling it from seat one.
        holder: (i * 3 + n) % item.seats < taken ? `guest:${guests[(i + n * 3) % guests.length]}` : null,
      }));
      await tx`insert into seats ${tx(rows)}`;
    }
  });
}

export async function timetable(ctx: Context, userId: string, zone?: number) {
  await ensureTimetable(ctx, userId, zone);
  const sessions = await ctx.sql<{ id: string; item_id: string; starts_at: Date; seats: number }[]>`
    select id, item_id, starts_at, seats from class_sessions
    where user_id = ${userId} and starts_at > now() order by starts_at`;
  const seats = await ctx.sql<SeatRow[]>`select * from seats where user_id = ${userId} order by session_id, seat`;
  return sessions.map((s) => ({
    id: s.id,
    item: s.item_id,
    startsAt: s.starts_at,
    seats: seats.filter((x) => x.session_id === s.id).map((x) => seatView(x, userId)),
  }));
}

type SeatRow = { session_id: string; seat: number; holder: string | null; hold_until: Date | null; order_id: string | null };

function seatView(s: SeatRow, userId: string): SeatView {
  if (s.order_id) return { seat: s.seat, state: "booked" };
  if (s.holder?.startsWith("guest:") && !s.hold_until) return { seat: s.seat, state: "taken", guest: s.holder.slice(6) };
  if (!s.holder || (s.hold_until && s.hold_until.getTime() < Date.now())) return { seat: s.seat, state: "free" };
  const holdUntil = s.hold_until?.toISOString();
  return { seat: s.seat, state: s.holder === userId ? "mine" : "held", ...(holdUntil ? { holdUntil } : {}) };
}

/**
 * Puts a ten-minute hold on a seat. One conditional update decides who gets it: if two people press
 * at the same moment, the database lets exactly one of them through.
 */
export async function holdSeat(ctx: Context, userId: string, sessionId: string, seat: number, holder = userId): Promise<Date> {
  const until = new Date(Date.now() + holdMinutes * 60_000);
  const got = await ctx.sql.begin(async (tx) => {
    const [row] = await tx`
      update seats set holder = ${holder}, hold_until = ${until}
      where session_id = ${sessionId} and user_id = ${userId} and seat = ${seat} and order_id is null
        and (holder is null or holder = ${holder} or hold_until < now())
      returning seat`;
    if (!row) return false;
    // One seat per person: moving to another chair gives up the first.
    await tx`
      update seats set holder = null, hold_until = null
      where session_id = ${sessionId} and user_id = ${userId} and seat <> ${seat} and holder = ${holder} and order_id is null`;
    return true;
  });
  if (!got) throw new ApiError(409, "seat_taken");
  return until;
}

export async function releaseSeat(ctx: Context, userId: string, sessionId: string): Promise<void> {
  await ctx.sql`
    update seats set holder = null, hold_until = null
    where session_id = ${sessionId} and user_id = ${userId} and holder = ${userId} and order_id is null`;
}

/** Cancels a booking. Early enough, the deposit is released or returned; later it is kept. */
export async function cancelBooking(ctx: Context, order: OrderRow, requestKey: string): Promise<"returned" | "kept"> {
  const [payment] = await ctx.sql<PaymentRow[]>`
    select * from payments where order_id = ${order.id} and not surplus and state in ('authorized', 'paid')`;
  if (!payment || order.status !== "confirmed") throw new ApiError(409, "not_a_booking");
  const startsAt = new Date(String(order.detail.startsAt)).getTime();
  const free = startsAt - Date.now() > freeCancelHours * 3_600_000;
  if (free) {
    if (payment.state === "authorized") {
      const facts = await ctx.providers[payment.provider].cancel(payment.provider_ref!, `cancel_${payment.id}`);
      await learn(ctx, payment.id, facts, { source: "server", type: "deposit.released" });
    } else {
      await refundPayment(ctx, order.user_id, payment.id, { reason: "booking_canceled", requestKey });
    }
    return "returned";
  }
  await takeDeposit(ctx, payment);
  await ctx.sql.begin(async (tx) => {
    await tx`update orders set status = 'canceled' where id = ${order.id}`;
    await tx`update seats set order_id = null, holder = null, hold_until = null where order_id = ${order.id}`;
  });
  return "kept";
}

/** Turns the hold into a charge: when the class begins (see sweep), or when the guest cancels too late. */
export async function takeDeposit(ctx: Context, payment: PaymentRow): Promise<PaymentRow> {
  if (payment.state !== "authorized") return payment;
  const amount = parseFacts(payment.facts).authorized;
  const facts = await ctx.providers[payment.provider].capture(payment.provider_ref!, amount, `capture_${payment.id}`);
  return learn(ctx, payment.id, facts, { source: "server", type: "deposit.taken" });
}
