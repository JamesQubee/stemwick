// Stand-in for payOS (VietQR), following its public API documentation: request signature, response
// envelope, status names and the HMAC over the sorted data fields of a webhook. No real money, no
// connection to payOS.
import { Hono } from "hono";
import { payosHmac, payosSortedData } from "../providers/payos-signature.ts";
import { type Deliver, SimBank, type SimPayment, simId } from "./store.ts";
import { vietQr } from "./vietqr.ts";

const statusOf = (p: SimPayment) =>
  p.status === "succeeded" ? "PAID" : p.status === "canceled" ? "CANCELLED" : p.status === "expired" ? "EXPIRED" : "PENDING";

export function payosSimulator(bank: SimBank, checksumKey: string, publicUrl: () => string) {
  const app = new Hono();
  const ok = (data: Record<string, unknown>) => ({
    code: "00",
    desc: "success",
    data,
    signature: payosHmac(payosSortedData(data), checksumKey),
  });
  app.use("*", async (c, next) => {
    if (!c.req.header("x-client-id") || !c.req.header("x-api-key")) return c.json({ code: "401", desc: "Unauthorized" }, 401);
    await next();
  });

  app.post("/v2/payment-requests", async (c) => {
    const b = (await c.req.json()) as any;
    const signed = `amount=${b.amount}&cancelUrl=${b.cancelUrl}&description=${b.description}&orderCode=${b.orderCode}&returnUrl=${b.returnUrl}`;
    if (payosHmac(signed, checksumKey) !== b.signature) return c.json({ code: "201", desc: "Invalid signature" }, 400);
    const p = await bank.open({
      ref: simId("pl_"),
      provider: "payos",
      // The real payOS refuses a second request with the same orderCode; this one returns the first.
      key: String(b.orderCode),
      amount: b.amount,
      currency: "VND",
      meta: { orderCode: b.orderCode, description: b.description },
      expiresAt: b.expiredAt ? new Date(b.expiredAt * 1000) : new Date(Date.now() + 15 * 60_000),
    });
    return c.json(
      ok({
        paymentLinkId: p.ref,
        orderCode: b.orderCode,
        amount: p.amount,
        currency: "VND",
        description: b.description,
        status: statusOf(p),
        checkoutUrl: `${publicUrl()}/bank/vietqr/${p.ref}`,
        qrCode: vietQr({ bankBin: "970499", account: "0000STEMWICK", amount: p.amount, note: b.description }),
      }),
    );
  });

  app.get("/v2/payment-requests/:id", async (c) => {
    const p = await bank.get("payos", c.req.param("id"));
    if (!p) return c.json({ code: "101", desc: "Not found" }, 404);
    return c.json(ok({ id: p.ref, orderCode: p.meta.orderCode, amount: p.amount, amountPaid: p.captured, status: statusOf(p) }));
  });

  app.post("/v2/payment-requests/:id/cancel", async (c) => {
    const p = await bank.cancel("payos", c.req.param("id"));
    if (!p) return c.json({ code: "102", desc: "Cannot be cancelled" }, 400);
    return c.json(ok({ id: p.ref, orderCode: p.meta.orderCode, status: statusOf(p) }));
  });
  return app;
}

/** payOS only reports money that arrived; an expired or cancelled code stays silent. */
export async function notifyPayos(deliver: Deliver, p: SimPayment, checksumKey: string) {
  if (p.status !== "succeeded") return;
  const data = {
    orderCode: p.meta.orderCode,
    amount: p.captured,
    description: p.meta.description,
    accountNumber: "0000STEMWICK",
    reference: `FT${p.ref.slice(-10).toUpperCase()}`,
    transactionDateTime: p.attempt_at.toISOString().replace("T", " ").slice(0, 19),
    currency: "VND",
    paymentLinkId: p.ref,
    code: "00",
    desc: "success",
  };
  const signature = payosHmac(payosSortedData(data), checksumKey);
  const body = JSON.stringify({ code: "00", desc: "success", success: true, data, signature });
  await deliver("payos", { "content-type": "application/json" }, body);
}
