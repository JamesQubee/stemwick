// Webhooks are stored first and processed after. A message that cannot be processed now is safe and
// will be tried again, so the provider gets its 200 all the same; a repeated one is recognised by its
// id.
import { type PlanRow, readBillingEvent } from "../billing/types.ts";
import type { Context } from "../context.ts";
import { onBillingEvent } from "../plans.ts";
import type { ProviderEvent } from "../providers/types.ts";
import { webhookFaults } from "../lab/faults.ts";
import type { PaymentRow, ProviderName } from "./rows.ts";
import { learn, logEvent } from "./settle.ts";

type InboxRow = {
  id: number;
  provider: ProviderName;
  event_id: string;
  type: string;
  provider_ref: string | null;
  payload: unknown;
  attempts: number;
};

const maxAttempts = 8;

export async function receive(ctx: Context, name: ProviderName, headers: Headers, body: string): Promise<void> {
  const event = await ctx.providers[name].verify(headers, body);
  if (!event) return;
  const about = await subjectOf(ctx, name, event);
  // Anyone could have sent this. Keeping messages about payments nobody knows would let a stranger
  // fill the database.
  if (!about && event.unsigned) return;

  const fault = about ? await webhookFaults(ctx, about.userId) : { lose: false, delayMs: 0, repeat: 0 };
  if (fault.lose) {
    await logEvent(ctx.sql, about!, { source: "lab", type: "webhook.lost", detail: { event: event.type } });
    return;
  }
  // A repeated message is followed again if it is unsigned (see ProviderEvent) or was given up earlier.
  const again = ctx.sql`(${event.unsigned ?? false} or coalesce(webhook_inbox.outcome, '') like 'error:%')`;
  for (let copy = 0; copy <= fault.repeat; copy++) {
    const [row] = await ctx.sql<{ deliveries: number }[]>`
      insert into webhook_inbox (provider, event_id, type, provider_ref, user_id, payload, process_after)
      values (${name}, ${event.id}, ${event.type}, ${event.ref}, ${about?.userId ?? null},
              ${ctx.sql.json(event.payload as never)}, clock_timestamp() + ${`${fault.delayMs} milliseconds`}::interval)
      on conflict (provider, event_id) do update set deliveries = webhook_inbox.deliveries + 1,
        processed_at = case when ${again} then null else webhook_inbox.processed_at end,
        process_after = case when ${again} then excluded.process_after else webhook_inbox.process_after end,
        attempts = case when ${again} then 0 else webhook_inbox.attempts end
      returning deliveries`;
    if (about) {
      await logEvent(ctx.sql, about, {
        source: "webhook",
        type: row!.deliveries > 1 ? "webhook.repeated" : fault.delayMs ? "webhook.delayed" : "webhook.received",
        detail: { event: event.type, copy: row!.deliveries, ...(fault.delayMs ? { delayMs: fault.delayMs } : {}) },
      });
    }
  }
  await drain(ctx, about?.userId ?? null);
}

/** Whose payment or subscription a message is about, if it is one of ours. */
async function subjectOf(ctx: Context, name: ProviderName, event: ProviderEvent) {
  if (event.ref) {
    const [p] = await ctx.sql<PaymentRow[]>`select * from payments where provider = ${name} and provider_ref = ${event.ref}`;
    return p && { userId: p.user_id, orderId: p.order_id, paymentId: p.id };
  }
  const subscription = readBillingEvent(event.payload)?.subscription;
  if (!subscription) return undefined;
  const [plan] = await ctx.sql<PlanRow[]>`select * from subscriptions where provider_ref = ${subscription}`;
  return plan && { userId: plan.user_id, orderId: plan.order_id };
}

/** Processes what is due: for one visitor, for nobody in particular (null), or for everyone. */
export async function drain(ctx: Context, userId?: string | null, limit = 20): Promise<number> {
  const whose = userId === undefined ? ctx.sql`true` : ctx.sql`user_id is not distinct from ${userId}::uuid`;
  let done = 0;
  while (done < limit) {
    // Taking a message also postpones it, so a crash in the middle only means a retry later.
    const [row] = await ctx.sql<InboxRow[]>`
      update webhook_inbox set attempts = attempts + 1, process_after = now() + interval '20 seconds'
      where id = (
        select id from webhook_inbox
        where processed_at is null and process_after <= now()
          and ${whose}
        order by id limit 1 for update skip locked)
      returning *`;
    if (!row) break;
    done++;
    try {
      const outcome = await handle(ctx, row);
      await ctx.sql`update webhook_inbox set processed_at = clock_timestamp(), outcome = ${outcome} where id = ${row.id}`;
    } catch (error) {
      const final = row.attempts >= maxAttempts;
      await ctx.sql`
        update webhook_inbox set outcome = ${`error: ${(error as Error).message}`.slice(0, 300)},
          process_after = now() + ${`${2 ** row.attempts} seconds`}::interval,
          processed_at = ${final ? new Date() : null}
        where id = ${row.id}`;
    }
  }
  return done;
}

async function handle(ctx: Context, row: InboxRow): Promise<string> {
  if (row.provider_ref === null) return onBillingEvent(ctx, row.type, row.payload);
  const [payment] = await ctx.sql<PaymentRow[]>`
    select * from payments where provider = ${row.provider} and provider_ref = ${row.provider_ref}`;
  // Renewals of a subscription are charged by the billing company and have no checkout of ours.
  if (!payment) return "not one of our checkouts";
  const facts = await ctx.providers[row.provider].read({ type: row.type, ref: row.provider_ref, payload: row.payload });
  if (!facts) return "nothing to learn";
  const after = await learn(ctx, payment.id, facts, { source: "webhook", type: "webhook.processed", detail: { event: row.type } });
  return `${payment.state} -> ${after.state}`;
}

/** Lab: processes every message about a payment once more, newest first. */
export async function replay(ctx: Context, paymentId: string): Promise<number> {
  const rows = await ctx.sql<InboxRow[]>`
    select i.* from webhook_inbox i join payments p on p.provider = i.provider and p.provider_ref = i.provider_ref
    where p.id = ${paymentId} order by i.id desc`;
  for (const row of rows) await handle(ctx, row);
  return rows.length;
}
