import { z } from "zod";
import type { Context } from "./context.ts";
import { ApiError } from "./errors.ts";
import { currencyOf } from "./payments/methods.ts";
import type { Currency, OrderLine, OrderRow, Region } from "./payments/rows.ts";
import { logEvent } from "./payments/settle.ts";

export const regionSchema = z.enum(["EU", "US", "RU", "VN"]);

const shop = z.object({
  kind: z.literal("shop"),
  stems: z
    .array(z.object({ item: z.string().regex(/^stem:[a-z]+$/), qty: z.int().min(1).max(40) }))
    .min(1)
    .max(12),
  wrap: z.string().regex(/^[a-z]{2,12}$/).default("kraft"),
  ribbon: z.string().regex(/^[a-z]{2,12}$/).default("raspberry"),
  note: z.string().trim().max(140).default(""),
  slot: z.string().regex(/^\d{4}-\d{2}-\d{2}T\d{2}$/),
});
const plan = z.object({ kind: z.literal("plan"), size: z.enum(["s", "m", "l"]), everyWeeks: z.union([z.literal(1), z.literal(2), z.literal(4)]) });
const booking = z.object({ kind: z.literal("class"), sessionId: z.uuid(), seat: z.int().min(1).max(16) });

export const orderSchema = z.intersection(
  z.object({
    region: regionSchema,
    /** What the app showed to the customer. Never used as the price, only compared with it. */
    expected: z.int().positive(),
  }),
  z.discriminatedUnion("kind", [shop, plan, booking]),
);
export type OrderInput = z.infer<typeof orderSchema>;
export type Wanted = { region: Region } & z.infer<typeof shop | typeof plan | typeof booking>;

async function pricesOf(ctx: Context, currency: Currency, items: string[]): Promise<Map<string, number>> {
  const rows = await ctx.sql<{ item_id: string; amount: number }[]>`
    select item_id, amount from prices where currency = ${currency} and item_id in ${ctx.sql(items)}`;
  return new Map(rows.map((r) => [r.item_id, r.amount]));
}

const deliveryHours = new Set(["10", "14", "18"]);
/** A delivery slot [days] from now, for the lab and the tests. */
export const slotIn = (days: number) => `${new Date(Date.now() + days * 86_400_000).toISOString().slice(0, 10)}T14`;

type Quote = { currency: Currency; lines: OrderLine[]; amount: number; detail: Record<string, unknown> };

/** What an order costs, at the shop's own prices. */
export async function quote(ctx: Context, userId: string, input: Wanted): Promise<Quote> {
  const currency = currencyOf[input.region];
  let wanted: { item: string; qty: number }[];
  let detail: Record<string, unknown>;

  if (input.kind === "shop") {
    const merged = new Map<string, number>();
    for (const s of input.stems) merged.set(s.item, (merged.get(s.item) ?? 0) + s.qty);
    wanted = [...merged].map(([item, qty]) => ({ item, qty }));
    wanted.push({ item: "extra:wrap", qty: 1 }, { item: "extra:delivery", qty: 1 });
    const day = Date.parse(`${input.slot.slice(0, 10)}T00:00Z`);
    const ahead = (day - Date.now()) / 86_400_000;
    // Two days of slack for time zones; the app only offers the next few days.
    if (!(ahead > -2 && ahead < 14) || !deliveryHours.has(input.slot.slice(11))) throw new ApiError(409, "slot_gone");
    detail = { wrap: input.wrap, ribbon: input.ribbon, note: input.note, slot: input.slot };
  } else if (input.kind === "plan") {
    wanted = [{ item: `plan:${input.size}`, qty: 1 }];
    detail = { size: input.size, everyWeeks: input.everyWeeks };
  } else {
    const [seat] = await ctx.sql<{ item_id: string; starts_at: Date; holder: string | null; hold_until: Date | null }[]>`
      select c.item_id, c.starts_at, s.holder, s.hold_until from seats s join class_sessions c on c.id = s.session_id
      where s.session_id = ${input.sessionId} and s.seat = ${input.seat} and s.user_id = ${userId} and s.order_id is null`;
    if (!seat || seat.holder !== userId || !seat.hold_until || seat.hold_until.getTime() < Date.now()) {
      throw new ApiError(409, "seat_not_held");
    }
    wanted = [{ item: seat.item_id, qty: 1 }];
    detail = { sessionId: input.sessionId, seat: input.seat, startsAt: seat.starts_at.toISOString(), holdUntil: seat.hold_until.toISOString() };
  }

  const prices = await pricesOf(ctx, currency, wanted.map((w) => w.item));
  const lines: OrderLine[] = wanted.map((w) => {
    const unit = prices.get(w.item);
    if (unit === undefined) throw new ApiError(422, "not_for_sale_here", { item: w.item });
    return { item: w.item, qty: w.qty, unit };
  });
  return { currency, lines, amount: lines.reduce((sum, l) => sum + l.unit * l.qty, 0), detail };
}

export async function createOrder(ctx: Context, userId: string, input: OrderInput): Promise<OrderRow> {
  const { currency, lines, amount, detail } = await quote(ctx, userId, input);
  if (amount !== input.expected) throw new ApiError(409, "price_changed", { amount, currency, sent: input.expected });

  const [order] = await ctx.sql<OrderRow[]>`
    insert into orders (user_id, kind, region, currency, amount, lines, detail)
    values (${userId}, ${input.kind}, ${input.region}, ${currency}, ${amount},
            ${ctx.sql.json(lines as never)}, ${ctx.sql.json(detail as never)})
    returning *`;
  if (input.kind === "plan") {
    await ctx.sql`
      insert into subscriptions (user_id, order_id, size, every_weeks, currency, amount)
      values (${userId}, ${order!.id}, ${input.size}, ${input.everyWeeks}, ${currency}, ${amount})`;
  }
  await logEvent(ctx.sql, { userId, orderId: order!.id }, { source: "app", type: "order.created", detail: { number: order!.number, amount, currency } });
  return order!;
}
