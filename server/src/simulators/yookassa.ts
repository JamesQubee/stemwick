// Stand-in for YooKassa's API v3, limited to SBP. Paths, fields, statuses, the Idempotence-Key header
// and the notification format follow the public documentation, so the adapter in
// providers/yookassa.ts is written against the real contract. No real money, no connection to YooKassa.
import { Hono } from "hono";
import { type Deliver, SimBank, type SimPayment, SimRefusal, simId } from "./store.ts";

const roubles = (minor: number) => (minor / 100).toFixed(2);
const minor = (value: string) => Math.round(Number(value) * 100);

export function yookassaView(p: SimPayment) {
  const status =
    p.status === "succeeded" ? "succeeded" : ["canceled", "expired", "declined"].includes(p.status) ? "canceled" : "pending";
  return {
    id: p.ref,
    status,
    paid: p.status === "succeeded",
    amount: { value: roubles(p.amount), currency: "RUB" },
    created_at: p.created_at.toISOString(),
    description: p.meta.description,
    metadata: p.meta.metadata,
    payment_method: { type: "sbp", id: p.ref, saved: false },
    refundable: p.status === "succeeded" && p.refunded < p.captured,
    refunded_amount: { value: roubles(p.refunded), currency: "RUB" },
    test: true,
    ...(status === "pending"
      ? { confirmation: { type: "redirect", return_url: p.meta.return_url, confirmation_url: p.meta.confirmation_url } }
      : {}),
    ...(p.status === "succeeded" ? { captured_at: p.attempt_at.toISOString() } : {}),
    ...(status === "canceled" ? { cancellation_details: { party: "payment_network", reason: reasonOf(p) } } : {}),
  };
}

function reasonOf(p: SimPayment): string {
  if (p.status === "expired") return "expired_on_confirmation";
  if (p.status === "canceled") return "canceled_by_merchant";
  return p.code ?? "general_decline";
}

export function yookassaSimulator(bank: SimBank, publicUrl: () => string) {
  const app = new Hono();
  const fail = (code: string, description: string) => ({ type: "error", id: simId("err_"), code, description });

  app.use("*", async (c, next) => {
    if (!c.req.header("authorization")?.startsWith("Basic ")) return c.json(fail("invalid_credentials", "Basic auth"), 401);
    await next();
  });

  app.post("/v3/payments", async (c) => {
    const key = c.req.header("idempotence-key");
    if (!key) return c.json(fail("invalid_request", "Idempotence-Key is required"), 400);
    const body = (await c.req.json()) as any;
    if (body.payment_method_data?.type !== "sbp" || body.amount?.currency !== "RUB") {
      return c.json(fail("invalid_request", "This simulator takes SBP payments in RUB only"), 400);
    }
    // SBP has no holds.
    if (body.capture !== true) return c.json(fail("invalid_request", "SBP needs capture: true"), 400);
    const ref = simId("sbp_");
    const p = await bank.open({
      ref,
      provider: "yookassa",
      key,
      amount: minor(body.amount.value),
      currency: "RUB",
      meta: {
        description: body.description,
        metadata: body.metadata,
        return_url: body.confirmation?.return_url,
        confirmation_url: `${publicUrl()}/bank/sbp/${ref}`,
      },
      expiresAt: new Date(Date.now() + 60 * 60_000),
    });
    return c.json(yookassaView(p));
  });

  app.get("/v3/payments/:id", async (c) => {
    const p = await bank.get("yookassa", c.req.param("id"));
    return p ? c.json(yookassaView(p)) : c.json(fail("not_found", "No such payment"), 404);
  });

  app.post("/v3/payments/:id/cancel", async (c) => {
    const p = await bank.cancel("yookassa", c.req.param("id"));
    return p ? c.json(yookassaView(p)) : c.json(fail("invalid_request", "Cannot be canceled"), 400);
  });

  app.post("/v3/refunds", async (c) => {
    const key = c.req.header("idempotence-key");
    if (!key) return c.json(fail("invalid_request", "Idempotence-Key is required"), 400);
    const body = (await c.req.json()) as any;
    try {
      const { id } = await bank.refund("yookassa", body.payment_id, minor(body.amount.value), key);
      return c.json({ id, payment_id: body.payment_id, status: "succeeded", amount: body.amount });
    } catch (error) {
      if (error instanceof SimRefusal) return c.json(fail("invalid_request", error.message), 400);
      throw error;
    }
  });
  return app;
}

/** The notification YooKassa sends. It carries no signature; the shop has to ask back. */
export async function notifyYookassa(deliver: Deliver, p: SimPayment) {
  const view = yookassaView(p);
  const body = JSON.stringify({ type: "notification", event: `payment.${view.status}`, object: view });
  await deliver("yookassa", { "content-type": "application/json" }, body);
}
