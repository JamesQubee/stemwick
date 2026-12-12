// Finishes what a crash or a lost message left behind. Nothing here is needed on a good day: webhooks
// and the app's own questions do the same work sooner. Runs for one visitor with their ordinary
// requests, and for everybody once a day.
import type { PlanRow } from "../billing/types.ts";
import { takeDeposit } from "../classes.ts";
import type { Context } from "../context.ts";
import { reconcilePlan } from "../plans.ts";
import { carryOut, type RefundRow } from "./refund.ts";
import type { PaymentRow } from "./rows.ts";
import { giveBack, learn } from "./settle.ts";

const batch = 25;

export async function sweep(ctx: Context, userId?: string): Promise<{ done: number; failed: number }> {
  const { sql } = ctx;
  const whose = userId ? sql`user_id = ${userId}` : sql`true`;
  let done = 0;
  let failed = 0;
  // One that cannot be finished now must not stand in the way of the others. Looking at a row also
  // marks it as looked at, so the next sweep starts with those that have waited longest.
  const each = async <T extends { id: string }>(what: string, rows: T[], finish: (row: T) => Promise<unknown>) => {
    for (const row of rows) {
      try {
        await finish(row);
        done++;
      } catch (error) {
        failed++;
        console.error(`sweep: ${what} ${row.id}:`, (error as Error).message);
      }
    }
  };

  const surplus = await sql<PaymentRow[]>`
    update payments set checked_at = now() where id in (
      select id from payments where surplus and state in ('authorized', 'paid', 'partially_refunded') and ${whose}
        and greatest(updated_at, checked_at) < now() - interval '30 seconds'
      order by coalesce(checked_at, created_at) limit ${batch} for update skip locked)
    returning *`;
  await each("surplus", surplus, (p) => giveBack(ctx, p));

  const refunds = await sql<RefundRow[]>`
    update refunds set tried_at = now() where id in (
      select id from refunds where state = 'pending' and ${whose} and tried_at < now() - interval '30 seconds'
      order by tried_at limit ${batch} for update skip locked)
    returning *`;
  await each("refund", refunds, (r) => carryOut(ctx, r));

  // Payments nobody has heard of for a while. A code can still be paid after it has expired or was
  // closed, so those are asked about for a few days more. The older the silence, the rarer the question.
  const silent = await sql<PaymentRow[]>`
    update payments set checked_at = now() where id in (
      select id from payments where provider_ref is not null and ${whose}
        and (state in ('created', 'requires_action', 'processing', 'failed')
          or (state in ('expired', 'canceled') and provider <> 'stripe'))
        and created_at > now() - interval '7 days'
        and coalesce(checked_at, created_at) < now() - greatest(interval '20 seconds', (now() - created_at) / 12)
      order by coalesce(checked_at, created_at) limit ${batch} for update skip locked)
    returning *`;
  await each("payment", silent, async (p) =>
    learn(ctx, p.id, await ctx.providers[p.provider].look(p.provider_ref!), { source: "server", type: "provider.asked" }),
  );

  // The class has begun: the deposit is no longer a hold but the price of the seat.
  const deposits = await sql<PaymentRow[]>`
    select p.* from payments p join orders o on o.id = p.order_id
    where p.state = 'authorized' and not p.surplus and o.kind = 'class' and ${userId ? sql`p.user_id = ${userId}` : sql`true`}
      and (o.detail ->> 'startsAt')::timestamptz < now() limit ${batch}`;
  await each("deposit", deposits, (p) => takeDeposit(ctx, p));

  const plans = await sql<PlanRow[]>`
    select * from subscriptions where provider_ref is not null and status not in ('incomplete', 'canceled') and ${whose}
      and created_at > now() - interval '60 days' and (checked_at is null or checked_at < now() - interval '1 minute')
    order by checked_at nulls first limit ${batch}`;
  await each("plan", plans, (p) => reconcilePlan(ctx, p));

  return { done, failed };
}
