import { Hono } from "hono";
import { bodyLimit } from "hono/body-limit";
import { z } from "zod";
import { issueGuest, userOf } from "./auth.ts";
import { cancelBooking, holdSeat, releaseSeat, timetable } from "./classes.ts";
import type { PlanRow } from "./billing/types.ts";
import type { Context } from "./context.ts";
import { config } from "./env.ts";
import { ApiError } from "./errors.ts";
import { audit } from "./lab/audit.ts";
import { arm, dropsResponse } from "./lab/faults.ts";
import { lastRuns, scenarios, startRun, stepRun } from "./lab/scenarios.ts";
import { addressOf, limit } from "./limits.ts";
import { createOrder, orderSchema, regionSchema } from "./orders.ts";
import { drain, receive } from "./payments/inbox.ts";
import { currencyOf, methodsFor } from "./payments/methods.ts";
import { refundPayment } from "./payments/refund.ts";
import type { OrderRow, PaymentRow, ProviderName } from "./payments/rows.ts";
import { logEvent } from "./payments/settle.ts";
import { cancelPayment, findOrder, refresh, startPayment } from "./payments/start.ts";
import { sweep } from "./payments/sweep.ts";
import { changePlan, findPlan, jumpToNextCharge, payOverdue, refreshPlan, useCard } from "./plans.ts";
import { BadSignature } from "./providers/types.ts";
import { bankPages } from "./simulators/bank-pages.ts";
import { feed, orderViews, paymentView, planView } from "./views.ts";

const methodSchema = z.enum(["card", "apple_pay", "google_pay", "ideal", "bancontact", "klarna", "sbp", "vietqr"]);
const uuid = z.uuid();

export function makeApp(ctx: Context) {
  const app = new Hono<{ Variables: { user: string } }>();

  app.onError((error, c) => {
    if (error instanceof ApiError) return c.json({ error: error.code, detail: error.detail }, error.status);
    if (error instanceof z.ZodError) return c.json({ error: "bad_request", detail: { where: error.issues[0]?.path.join(".") } }, 400);
    if (error instanceof SyntaxError) return c.json({ error: "bad_request", detail: {} }, 400);
    console.error(c.req.method, c.req.path, error);
    return c.json({ error: "server", detail: {} }, 500);
  });
  app.notFound((c) => c.json({ error: "not_found", detail: {} }, 404));

  app.route("/bank", bankPages(ctx));
  const api = new Hono<{ Variables: { user: string } }>();
  api.use("*", bodyLimit({ maxSize: 256 * 1024 }));
  api.use("*", async (c, next) => {
    await next();
    c.header("cache-control", "no-store");
  });

  // ---- open to everyone

  api.get("/health", async (c) => {
    await ctx.sql`select 1`;
    return c.json({ ok: true });
  });

  api.get("/config", (c) =>
    c.json({
      stripe: { publishableKey: config.stripePublishable ?? null, simulated: ctx.stripeSimulated },
      supabase: config.supabaseUrl ? { url: config.supabaseUrl, key: config.supabaseKey } : null,
      lab: config.lab,
      currencies: currencyOf,
    }),
  );

  api.get("/catalog", async (c) => {
    const items = await ctx.sql<{ id: string; kind: string; data: unknown }[]>`select id, kind, data from catalog_items order by kind, sort`;
    const prices = await ctx.sql<{ item_id: string; currency: string; amount: number }[]>`select * from prices`;
    return c.json(
      items.map((i) => ({
        ...i,
        prices: Object.fromEntries(prices.filter((p) => p.item_id === i.id).map((p) => [p.currency, p.amount])),
      })),
    );
  });

  api.get("/methods", (c) => {
    const { region, kind } = z.object({ region: regionSchema, kind: z.enum(["shop", "plan", "class"]) }).parse(c.req.query());
    const simulated = (provider: ProviderName) => provider !== "stripe" || ctx.stripeSimulated;
    return c.json(methodsFor(region, kind).map((o) => ({ method: o.method, hold: kind === "class" && o.hold, simulated: simulated(o.provider) })));
  });

  api.post("/session", async (c) => {
    if (config.supabaseUrl) throw new ApiError(404, "use_supabase");
    await limit(ctx, `session:${addressOf(c.req.raw.headers)}`, 30, 60);
    return c.json(await issueGuest());
  });

  api.post("/webhooks/:provider", async (c) => {
    const name = c.req.param("provider");
    if (!Object.hasOwn(ctx.providers, name)) return c.notFound();
    try {
      await receive(ctx, name as ProviderName, c.req.raw.headers, await c.req.text());
    } catch (error) {
      if (error instanceof BadSignature || error instanceof SyntaxError) return c.json({ error: "bad_signature" }, 400);
      throw error;
    }
    return c.json({ received: true });
  });

  api.get("/cron/sweep", async (c) => {
    if (config.cronSecret && c.req.header("authorization") !== `Bearer ${config.cronSecret}`) throw new ApiError(401, "signed_out");
    const processed = await drain(ctx, undefined, 100);
    const swept = await sweep(ctx);
    await ctx.sql`delete from usage_limits where slot < now() - interval '2 days'`;
    await ctx.sql`delete from webhook_inbox where received_at < now() - interval '30 days'`;
    return c.json({ processed, swept });
  });

  // ---- one visitor, only their own things

  api.use("*", async (c, next) => {
    c.set("user", await userOf(c.req.header("authorization")));
    await next();
  });

  const id = (c: { req: { param(name: string): string | undefined } }) => {
    const parsed = uuid.safeParse(c.req.param("id"));
    if (!parsed.success) throw new ApiError(404, "not_found");
    return parsed.data;
  };
  const keyOf = (c: { req: { header(name: string): string | undefined } }) => {
    const key = c.req.header("idempotency-key");
    if (!key || key.length < 16 || key.length > 80) throw new ApiError(400, "key_required");
    return key;
  };

  api.get("/orders", async (c) => {
    await drain(ctx, c.var.user);
    await sweep(ctx, c.var.user);
    const orders = await ctx.sql<OrderRow[]>`
      select * from orders where user_id = ${c.var.user} order by created_at desc limit 30`;
    return c.json(await orderViews(ctx, orders));
  });

  api.post("/orders", async (c) => {
    await limit(ctx, `orders:${c.var.user}`, 120, 60);
    const order = await createOrder(ctx, c.var.user, orderSchema.parse(await c.req.json()));
    return c.json((await orderViews(ctx, [order]))[0], 201);
  });

  api.get("/orders/:id", async (c) => {
    await drain(ctx, c.var.user);
    await sweep(ctx, c.var.user);
    const orderId = id(c);
    // A payment that has been silent for too long is looked up at the provider.
    const live = await ctx.sql<{ id: string }[]>`
      select id from payments where order_id = ${orderId} and user_id = ${c.var.user}
        and state in ('created', 'requires_action', 'processing', 'failed')`;
    for (const p of live) {
      await refresh(ctx, c.var.user, p.id).catch((error) => console.error("refresh", p.id, error));
    }
    return c.json((await orderViews(ctx, [await findOrder(ctx, c.var.user, orderId)]))[0]);
  });

  api.post("/orders/:id/pay", async (c) => {
    await limit(ctx, `pay:${c.var.user}`, 120, 60);
    const { method } = z.object({ method: methodSchema }).parse(await c.req.json());
    const payment = await startPayment(ctx, c.var.user, id(c), method, keyOf(c));
    if (await dropsResponse(ctx, c.var.user)) {
      // Lab: everything has happened, but the answer never reaches the app.
      await logEvent(ctx.sql, { userId: c.var.user, orderId: payment.order_id, paymentId: payment.id }, { source: "lab", type: "answer.lost" });
      return c.json({ error: "answer_lost", detail: {} }, 504);
    }
    return c.json(paymentView(payment));
  });

  api.post("/orders/:id/cancel-booking", async (c) => {
    const order = await findOrder(ctx, c.var.user, id(c));
    return c.json({ deposit: await cancelBooking(ctx, order, keyOf(c)) });
  });

  api.get("/payments/:id", async (c) => {
    await drain(ctx, c.var.user);
    // "now" is sent when the app comes back to the foreground or the payment sheet has closed.
    return c.json(paymentView(await refresh(ctx, c.var.user, id(c), c.req.query("now") ? 0 : undefined)));
  });

  const findPayment = async (userId: string, paymentId: string) => {
    const [p] = await ctx.sql<PaymentRow[]>`select * from payments where id = ${paymentId} and user_id = ${userId}`;
    if (!p) throw new ApiError(404, "payment_not_found");
    return p;
  };

  api.post("/payments/:id/cancel", async (c) => c.json(paymentView(await cancelPayment(ctx, await findPayment(c.var.user, id(c))))));

  api.post("/payments/:id/refund", async (c) => {
    const body = z
      .object({ reason: z.enum(["wilted", "wrong", "other"]), item: z.string().max(40).optional() })
      .parse(await c.req.json());
    const payment = await findPayment(c.var.user, id(c));
    const order = await findOrder(ctx, c.var.user, payment.order_id);
    if (order.kind !== "shop") throw new ApiError(409, "not_refundable_here");
    // The app names the stem, the server knows what it cost.
    const line = body.item ? order.lines.find((l) => l.item === body.item) : undefined;
    if (body.item && !line) throw new ApiError(422, "not_in_order");
    const after = await refundPayment(ctx, c.var.user, payment.id, {
      ...(line ? { amount: line.unit, line } : {}),
      reason: body.reason,
      requestKey: keyOf(c),
    });
    return c.json(paymentView(after));
  });

  api.get("/feed", async (c) => {
    await drain(ctx, c.var.user);
    const order = c.req.query("order");
    return c.json(await feed(ctx, c.var.user, Number(c.req.query("after")) || 0, order ? uuid.parse(order) : undefined));
  });

  // ---- weekly flowers

  const planOf = async (c: Parameters<typeof id>[0] & { var: { user: string } }) => findPlan(ctx, c.var.user, id(c));

  api.get("/plans", async (c) => {
    await drain(ctx, c.var.user);
    await sweep(ctx, c.var.user);
    const plans = await ctx.sql<PlanRow[]>`
      select * from subscriptions where user_id = ${c.var.user} and provider_ref is not null order by created_at desc limit 10`;
    return c.json(plans.map(planView));
  });
  api.get("/plans/:id", async (c) => {
    await drain(ctx, c.var.user);
    const plan = await refreshPlan(ctx, await planOf(c));
    const bills = await ctx.sql<{ id: string; amount: number; status: string; at: Date; attempts: number }[]>`
      select id, amount, status, at, attempts from subscription_invoices where subscription_id = ${plan.id} order by at desc limit 12`;
    const overdue = plan.status === "past_due" ? await ctx.billing.overdue(plan) : null;
    return c.json({ ...planView(plan), busy: await ctx.billing.clockBusy(plan), bills, overdue });
  });
  api.post("/plans/:id/jump", async (c) => {
    await limit(ctx, `jump:${c.var.user}`, 30, 60);
    return c.json(planView(await jumpToNextCharge(ctx, await planOf(c))));
  });
  api.post("/plans/:id/card", async (c) => {
    const { card } = z.object({ card: z.enum(["good", "declining"]) }).parse(await c.req.json());
    return c.json(planView(await useCard(ctx, await planOf(c), card)));
  });
  api.post("/plans/:id/pay-overdue", async (c) => c.json(planView(await payOverdue(ctx, await planOf(c)))));
  api.post("/plans/:id/:action", async (c) => {
    const action = z.enum(["skip", "pause", "resume", "cancel"]).safeParse(c.req.param("action"));
    if (!action.success) return c.notFound();
    return c.json(planView(await changePlan(ctx, await planOf(c), action.data)));
  });

  // ---- classes

  api.get("/classes", async (c) => {
    const zone = z.coerce.number().int().min(-720).max(840).optional().parse(c.req.query("zone"));
    return c.json(await timetable(ctx, c.var.user, zone));
  });
  api.post("/classes/:id/hold", async (c) => {
    const { seat } = z.object({ seat: z.int().min(1).max(16) }).parse(await c.req.json());
    return c.json({ holdUntil: await holdSeat(ctx, c.var.user, id(c), seat) });
  });
  api.delete("/classes/:id/hold", async (c) => {
    await releaseSeat(ctx, c.var.user, id(c));
    return c.json({ released: true });
  });

  // ---- simulators and the payment lab

  api.post("/sim/card/:id", async (c) => {
    if (!ctx.stripeSimulated) return c.notFound();
    const { card } = z.object({ card: z.enum(["good", "declined", "challenge"]) }).parse(await c.req.json());
    const payment = await findPayment(c.var.user, id(c));
    await ctx.customer.payByCard(payment, card);
    return c.json(paymentView(await findPayment(c.var.user, payment.id)));
  });

  api.use("/lab/*", async (_c, next) => {
    if (!config.lab) throw new ApiError(404, "not_found");
    await next();
  });
  api.get("/lab/audit", async (c) => {
    await limit(ctx, `audit:${c.var.user}`, 120, 60);
    await sweep(ctx, c.var.user);
    return c.json(await audit(ctx, c.var.user));
  });
  api.post("/lab/faults", async (c) => {
    const { kind } = z.object({ kind: z.enum(["delay_webhook", "repeat_webhook", "drop_response", "lose_webhook"]) }).parse(await c.req.json());
    await arm(ctx, c.var.user, kind, { delay_webhook: 8_000, repeat_webhook: 4, drop_response: 0, lose_webhook: 0 }[kind]);
    return c.json({ armed: kind });
  });
  api.get("/lab/scenarios", async (c) => c.json({ scenarios: Object.keys(scenarios), last: await lastRuns(ctx, c.var.user) }));
  api.post("/lab/runs", async (c) => {
    await limit(ctx, `lab:${c.var.user}`, 90, 60);
    const { scenario } = z.object({ scenario: z.string() }).parse(await c.req.json());
    return c.json(await startRun(ctx, c.var.user, scenario), 201);
  });
  api.post("/lab/runs/:id/step", async (c) => c.json(await stepRun(ctx, c.var.user, id(c))));

  app.route("/api", api);
  return app;
}
