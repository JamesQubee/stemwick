import { afterAll, describe, expect, test } from "vitest";
import { slotIn } from "../src/orders.ts";
import { openShop } from "./shop.ts";

const shop = openShop();
afterAll(shop.close);

async function visitor() {
  const { token } = (await (await shop.app.request("/api/session", { method: "POST" })).json()) as { token: string };
  return async (method: string, path: string, body?: unknown, headers: Record<string, string> = {}) => {
    const res = await shop.app.request(`/api${path}`, {
      method,
      headers: { authorization: `Bearer ${token}`, "content-type": "application/json", ...headers },
      ...(body === undefined ? {} : { body: JSON.stringify(body) }),
    });
    return { status: res.status, body: (await res.json()) as any };
  };
}

const bouquet = {
  kind: "shop",
  region: "EU",
  expected: 3 * 650 + 300 + 590,
  stems: [{ item: "stem:peony", qty: 3 }],
  wrap: "kraft",
  ribbon: "raspberry",
  note: "",
  slot: slotIn(2),
};

describe("over HTTP", () => {
  test("from an empty basket to a refund", async () => {
    const call = await visitor();
    const order = (await call("POST", "/orders", bouquet)).body;
    expect(order).toMatchObject({ amount: 2840, status: "open", payments: [] });
    const methods = (await call("GET", "/methods?region=EU&kind=shop")).body;
    expect(methods.map((m: any) => m.method)).toEqual(["apple_pay", "google_pay", "card", "ideal", "bancontact", "klarna"]);
    const key = { "idempotency-key": shop.key() };
    const payment = (await call("POST", `/orders/${order.id}/pay`, { method: "card" }, key)).body;
    expect((await call("POST", `/sim/card/${payment.id}`, { card: "good" })).body.state).toBe("paid");
    const back = await call("POST", `/payments/${payment.id}/refund`, { reason: "wilted", item: "stem:peony" }, { "idempotency-key": shop.key() });
    expect(back.body).toMatchObject({ state: "partially_refunded", refunded: 650, action: null });
    const events = (await call("GET", "/feed?after=0")).body;
    expect(events.map((e: any) => e.type)).toEqual([
      "order.created", "payment.started", "payment.opened", "webhook.received", "webhook.processed", "refund.asked", "refund.done",
    ]);
    expect((await call("GET", "/lab/audit")).body).toMatchObject([{ orders: 1, charges: 1, shop: 2190, ledger: 2190, provider: 2190, ok: true }]);
  });

  test("the price in the request is compared, never used", async () => {
    const call = await visitor();
    const answer = await call("POST", "/orders", { ...bouquet, expected: 1 });
    expect(answer).toMatchObject({ status: 409, body: { error: "price_changed", detail: { amount: 2840, sent: 1 } } });
  });

  test("a lost answer and a retry with the same key", async () => {
    const call = await visitor();
    const order = (await call("POST", "/orders", bouquet)).body;
    await call("POST", "/lab/faults", { kind: "drop_response" });
    const key = { "idempotency-key": shop.key() };
    expect((await call("POST", `/orders/${order.id}/pay`, { method: "card" }, key)).status).toBe(504);
    expect((await call("POST", `/orders/${order.id}/pay`, { method: "card" }, key)).status).toBe(200);
    expect((await call("GET", `/orders/${order.id}`)).body.payments).toHaveLength(1);
  });

  test("without a token or with a broken one there is no access", async () => {
    expect((await shop.app.request("/api/orders")).status).toBe(401);
    expect((await shop.app.request("/api/orders", { headers: { authorization: "Bearer x.y.z" } })).status).toBe(401);
    const call = await visitor();
    const order = (await call("POST", "/orders", bouquet)).body;
    const other = await visitor();
    expect((await other("GET", `/orders/${order.id}`)).status).toBe(404);
    expect((await other("POST", `/orders/${order.id}/pay`, { method: "card" }, { "idempotency-key": shop.key() })).status).toBe(404);
  });

  test("a payment needs a key", async () => {
    const call = await visitor();
    const order = (await call("POST", "/orders", bouquet)).body;
    expect(await call("POST", `/orders/${order.id}/pay`, { method: "card" })).toMatchObject({ status: 400, body: { error: "key_required" } });
  });

  test("nonsense is refused politely", async () => {
    const call = await visitor();
    expect((await call("POST", "/orders", { ...bouquet, stems: [{ item: "stem:peony", qty: -3 }] })).status).toBe(400);
    expect((await call("POST", "/orders", { ...bouquet, stems: [{ item: "stem:rose", qty: 1 }] })).status).toBe(422);
    expect((await call("GET", "/orders/none")).status).toBe(404);
    expect((await call("GET", "/payments/00000000-0000-4000-8000-000000000000")).status).toBe(404);
  });

  test("the bank page behind a QR code pays the order", async () => {
    const call = await visitor();
    const order = (await call("POST", "/orders", { ...bouquet, region: "RU", expected: 3 * 59000 + 20000 + 39000 })).body;
    const payment = (await call("POST", `/orders/${order.id}/pay`, { method: "sbp" }, { "idempotency-key": shop.key() })).body;
    const path = new URL(payment.action.url).pathname;
    const page = await (await shop.app.request(path, { headers: { "accept-language": "ru-RU,ru" } })).text();
    expect(page).toContain("Симулятор");
    expect(page).toContain("2 360,00");
    const form = new URLSearchParams({ answer: "pay" });
    expect((await shop.app.request(path, { method: "POST", body: form, headers: { "content-type": "application/x-www-form-urlencoded" } })).status).toBe(303);
    expect((await call("GET", `/payments/${payment.id}`)).body.state).toBe("paid");
  });
});
