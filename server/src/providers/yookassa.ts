import type { Facts } from "../payments/facts.ts";
import { BadSignature, type Provider, ProviderRefusal } from "./types.ts";

type Fetch = (path: string, init?: RequestInit) => Promise<Response>;
type Money = { value: string; currency: string };
type YooPayment = {
  id: string;
  status: "pending" | "waiting_for_capture" | "succeeded" | "canceled";
  amount: Money;
  refunded_amount?: Money;
  confirmation?: { confirmation_url: string };
  cancellation_details?: { reason: string };
};

const known = new Set(["payment.succeeded", "payment.waiting_for_capture", "payment.canceled", "refund.succeeded"]);
const minor = (m: Money | undefined) => Math.round(Number(m?.value ?? 0) * 100);
const money = (amount: number): Money => ({ value: (amount / 100).toFixed(2), currency: "RUB" });

function factsOf(p: YooPayment): Partial<Facts> {
  const at = Date.now();
  switch (p.status) {
    case "succeeded":
      return { captured: minor(p.amount), refunded: minor(p.refunded_amount) };
    case "canceled": {
      const reason = p.cancellation_details?.reason ?? "";
      if (reason === "expired_on_confirmation") return { closed: "expired" };
      if (reason === "canceled_by_merchant") return { closed: "canceled" };
      return { attempt: { at, status: "failed", code: reason || "declined" } };
    }
    default:
      return { attempt: { at, status: "requires_action" } };
  }
}

/** SBP (Faster Payments) through YooKassa's API v3. */
export function yookassaProvider(call: Fetch, returnUrl: string): Provider {
  async function request(path: string, init?: { body: unknown; key: string }): Promise<any> {
    const res = await call(path, {
      method: init ? "POST" : "GET",
      headers: {
        authorization: `Basic ${btoa("demo-shop:test_demo")}`,
        ...(init ? { "content-type": "application/json", "idempotence-key": init.key } : {}),
      },
      ...(init ? { body: JSON.stringify(init.body) } : {}),
    });
    const body = (await res.json()) as any;
    if (res.ok) return body;
    if (res.status < 500 && res.status !== 429) throw new ProviderRefusal(body.code, body.description);
    throw new Error(`YooKassa answered ${res.status}`);
  }

  return {
    name: "yookassa",

    async create(payment, order, key) {
      const p: YooPayment = await request("/v3/payments", {
        key,
        body: {
          amount: money(payment.amount),
          payment_method_data: { type: "sbp" },
          confirmation: { type: "redirect", return_url: returnUrl },
          capture: true,
          description: `Stemwick SW-${order.number}`,
          metadata: { payment_id: payment.id },
        },
      });
      const url = p.confirmation?.confirmation_url ?? "";
      return {
        ref: p.id,
        action: { type: "qr", payload: url, url, simulated: true },
        facts: { attempt: { at: Date.now(), status: "requires_action" } },
        expiresAt: new Date(Date.now() + 60 * 60_000),
      };
    },

    look: async (ref) => factsOf(await request(`/v3/payments/${ref}`)),

    async refund(ref, _payment, amount, key) {
      const r = await request("/v3/refunds", { key, body: { payment_id: ref, amount: money(amount) } });
      return { ref: r.id, facts: await this.look(ref) };
    },

    async capture() {
      throw new ProviderRefusal("no_holds", "SBP takes the money at once");
    },

    cancel: async (ref, key) => factsOf(await request(`/v3/payments/${ref}/cancel`, { key, body: {} })),

    async verify(_headers, body) {
      // YooKassa does not sign notifications, so this message only means "look at payment X": read()
      // asks the API for the truth and ignores the amounts and statuses written in the message.
      const n = JSON.parse(body) as { type?: string; event?: string; object?: { id?: string; payment_id?: string } };
      if (n.type !== "notification" || !n.event || !known.has(n.event)) throw new BadSignature("not a notification");
      const ref = n.event.startsWith("refund.") ? n.object?.payment_id : n.object?.id;
      if (typeof ref !== "string") throw new BadSignature("no payment id");
      // Only the question is kept, and one per kind of event: whatever a stranger sends, it stays small.
      return { id: `${n.event}:${ref}`, type: n.event, ref, payload: { event: n.event, ref }, unsigned: true };
    },

    read: async ({ ref }) => (ref ? factsOf(await request(`/v3/payments/${ref}`)) : null),
  };
}
