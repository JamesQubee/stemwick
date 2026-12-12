import { timingSafeEqual } from "node:crypto";
import type { Facts } from "../payments/facts.ts";
import { payosHmac, payosSortedData } from "./payos-signature.ts";
import { BadSignature, type Provider, ProviderRefusal } from "./types.ts";

type Fetch = (path: string, init?: RequestInit) => Promise<Response>;
type Link = { status: string; amount: number; amountPaid?: number };

function factsOf(p: Link): Partial<Facts> {
  switch (p.status) {
    case "PAID":
      return { captured: p.amountPaid ?? p.amount };
    case "CANCELLED":
      return { closed: "canceled" };
    case "EXPIRED":
      return { closed: "expired" };
    default:
      return { attempt: { at: Date.now(), status: "requires_action" } };
  }
}

/** Transfers from the shop back to customers. */
export type Payouts = {
  send(ref: string, amount: number, key: string): Promise<{ ref: string; refunded: number }>;
  total(ref: string): Promise<number>;
};

/**
 * VietQR bank transfers through payOS. payOS has no refund call, so the shop returns money as a bank
 * transfer of its own, and what went back has to be added to what payOS reports.
 */
export function payosProvider(call: Fetch, checksumKey: string, returnUrl: string, payouts: Payouts): Provider {
  async function request(path: string, body?: unknown): Promise<any> {
    const res = await call(path, {
      method: body ? "POST" : "GET",
      headers: { "x-client-id": "demo", "x-api-key": "demo", ...(body ? { "content-type": "application/json" } : {}) },
      ...(body ? { body: JSON.stringify(body) } : {}),
    });
    const answer = (await res.json()) as any;
    if (answer.code === "00") return answer.data;
    if (res.status < 500 && res.status !== 429) throw new ProviderRefusal(answer.code, answer.desc);
    throw new Error(`payOS answered ${res.status}`);
  }

  return {
    name: "payos",

    async create(payment, order) {
      // payOS identifies a request by a whole number. The order number alone would clash when the
      // customer starts over, so digits of the payment's own id follow it.
      const orderCode = order.number * 100_000 + (parseInt(payment.id.slice(0, 8), 16) % 100_000);
      const description = `SW${order.number}`;
      const signed = `amount=${payment.amount}&cancelUrl=${returnUrl}&description=${description}&orderCode=${orderCode}&returnUrl=${returnUrl}`;
      const expiresAt = new Date(Date.now() + 15 * 60_000);
      const p = await request("/v2/payment-requests", {
        amount: payment.amount,
        cancelUrl: returnUrl,
        description,
        orderCode,
        returnUrl,
        expiredAt: Math.floor(expiresAt.getTime() / 1000),
        signature: payosHmac(signed, checksumKey),
      });
      return {
        ref: p.paymentLinkId,
        action: { type: "qr", payload: p.qrCode, url: p.checkoutUrl, simulated: true },
        facts: { attempt: { at: Date.now(), status: "requires_action" } },
        expiresAt,
      };
    },

    look: async (ref) => ({ ...factsOf(await request(`/v2/payment-requests/${ref}`)), refunded: await payouts.total(ref) }),

    async refund(ref, _payment, amount, key) {
      const r = await payouts.send(ref, amount, key);
      return { ref: r.ref, facts: { refunded: r.refunded } };
    },

    async capture() {
      throw new ProviderRefusal("no_holds", "A bank transfer takes the money at once");
    },

    cancel: async (ref) => factsOf(await request(`/v2/payment-requests/${ref}/cancel`, { cancellationReason: "shop" })),

    async verify(_headers, body) {
      const n = JSON.parse(body) as { data?: Record<string, unknown>; signature?: string };
      if (!n.data || typeof n.signature !== "string") throw new BadSignature("incomplete message");
      const want = Buffer.from(payosHmac(payosSortedData(n.data), checksumKey), "hex");
      const got = Buffer.from(n.signature, "hex");
      if (got.length !== want.length || !timingSafeEqual(got, want)) throw new BadSignature("wrong signature");
      return { id: `paid:${n.data.reference}`, type: "payment.paid", ref: String(n.data.paymentLinkId), payload: n };
    },

    async read({ payload }) {
      // Signed, so the amount in the message can be trusted.
      const { data } = payload as { data: { amount: number; code: string } };
      return data.code === "00" ? { captured: data.amount } : null;
    },
  };
}
