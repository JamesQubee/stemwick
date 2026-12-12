import type { Context } from "../context.ts";

export type FaultKind = "delay_webhook" | "repeat_webhook" | "drop_response" | "lose_webhook";

/** Arms a fault for one visitor. It wears off after [times] uses. */
export async function arm(ctx: Context, userId: string, kind: FaultKind, arg = 0, times = 1): Promise<void> {
  await ctx.sql`
    insert into lab_faults (user_id, kind, remaining, arg) values (${userId}, ${kind}, ${times}, ${arg})
    on conflict (user_id, kind) do update set remaining = excluded.remaining, arg = excluded.arg`;
}

async function use(ctx: Context, userId: string, kind: FaultKind): Promise<number | null> {
  const [row] = await ctx.sql<{ arg: number }[]>`
    update lab_faults set remaining = remaining - 1
    where user_id = ${userId} and kind = ${kind} and remaining > 0 returning arg`;
  return row ? row.arg : null;
}

export async function webhookFaults(ctx: Context, userId: string): Promise<{ lose: boolean; delayMs: number; repeat: number }> {
  const lose = (await use(ctx, userId, "lose_webhook")) !== null;
  if (lose) return { lose, delayMs: 0, repeat: 0 };
  const delayMs = (await use(ctx, userId, "delay_webhook")) ?? 0;
  const repeat = (await use(ctx, userId, "repeat_webhook")) ?? 0;
  return { lose, delayMs, repeat };
}

export const dropsResponse = async (ctx: Context, userId: string) => (await use(ctx, userId, "drop_response")) !== null;

export async function disarm(ctx: Context, userId: string): Promise<void> {
  await ctx.sql`delete from lab_faults where user_id = ${userId}`;
}
