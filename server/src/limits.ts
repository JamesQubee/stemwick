import type { Context } from "./context.ts";
import { ApiError } from "./errors.ts";

/** Counts uses in fixed windows, in the database, so that every server instance shares the count. */
export async function limit(ctx: Context, bucket: string, max: number, minutes: number): Promise<void> {
  const slot = new Date(Math.floor(Date.now() / (minutes * 60_000)) * minutes * 60_000);
  const [row] = await ctx.sql<{ hits: number }[]>`
    insert into usage_limits (bucket, slot, hits) values (${bucket}, ${slot}, 1)
    on conflict (bucket, slot) do update set hits = usage_limits.hits + 1 returning hits`;
  if (row!.hits > max) throw new ApiError(429, "too_many", { minutes });
}

/** On Vercel x-real-ip is set by the platform and cannot be forged by the caller. */
export const addressOf = (headers: Headers) => headers.get("x-real-ip") ?? headers.get("x-forwarded-for")?.split(",").at(-1)?.trim() ?? "local";
