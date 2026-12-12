// Stands in for Stripe in automated tests and when no test key is configured. Same interface, same
// signed webhooks, state in our own database. The app says so on the card screen when it is used.
import { createHmac, timingSafeEqual } from "node:crypto";
import { config } from "../env.ts";
import type { Facts } from "../payments/facts.ts";
import { type Deliver, SimBank, type SimPayment, SimRefusal, simId } from "../simulators/store.ts";
import { BadSignature, type Provider, ProviderRefusal } from "./types.ts";

const secret = createHmac("sha256", config.appSecret).update("stripe").digest("hex");
const sign = (t: number, body: string) => createHmac("sha256", secret).update(`${t}.${body}`).digest("hex");

export function simulatedFacts(p: SimPayment): Partial<Facts> {
  const at = p.attempt_at.getTime();
  switch (p.status) {
    case "succeeded":
      return { captured: p.captured, refunded: p.refunded };
    case "authorized":
      return { authorized: p.authorized };
    case "canceled":
    case "expired":
      return { closed: p.status };
    case "declined":
      return { attempt: { at, status: "failed", code: p.code ?? "generic_decline" } };
    case "processing":
      return { attempt: { at, status: "requires_action" } };
    default:
      return { attempt: { at, status: "created" } };
  }
}

const refusals = async <T>(work: Promise<T>): Promise<T> => {
  try {
    return await work;
  } catch (error) {
    if (error instanceof SimRefusal) throw new ProviderRefusal(error.message, error.message);
    throw error;
  }
};
const found = (p: SimPayment | undefined): SimPayment => {
  if (!p) throw new ProviderRefusal("payment_intent_unexpected_state", "not possible in this state");
  return p;
};

export function simulatedStripe(bank: SimBank): Provider {
  return {
    name: "stripe",
    async create(payment, _order, key) {
      const p = await bank.open({
        ref: simId("pi_sim_"),
        provider: "stripe",
        key,
        amount: payment.amount,
        currency: payment.currency,
        capture: payment.capture,
        meta: { payment_id: payment.id },
      });
      return { ref: p.ref, action: { type: "sim_card", ref: p.ref }, facts: simulatedFacts(p) };
    },
    look: async (ref) => simulatedFacts(found(await bank.get("stripe", ref))),
    async refund(ref, _payment, amount, key) {
      const { id, payment } = await refusals(bank.refund("stripe", ref, amount, key));
      return { ref: id, facts: simulatedFacts(payment) };
    },
    capture: async (ref, amount) => simulatedFacts(found(await bank.capture("stripe", ref, amount))),
    cancel: async (ref) => simulatedFacts(found(await bank.cancel("stripe", ref))),
    async verify(headers, body) {
      const [, t = "", v1 = ""] = /^t=(\d+),v1=([0-9a-f]{64})$/.exec(headers.get("stripe-signature") ?? "") ?? [];
      if (!t || !timingSafeEqual(Buffer.from(sign(Number(t), body), "hex"), Buffer.from(v1, "hex"))) throw new BadSignature("wrong signature");
      const event = JSON.parse(body) as { id: string; type: string; ref?: string };
      return { id: event.id, type: event.type, ref: event.ref ?? null, payload: event };
    },
    read: async ({ payload }) => (payload as { facts: Partial<Facts> }).facts,
  };
}

async function send(deliver: Deliver, message: Record<string, unknown>): Promise<void> {
  const body = JSON.stringify({ id: simId("evt_sim_"), ...message });
  const t = Math.floor(Date.now() / 1000);
  await deliver("stripe", { "stripe-signature": `t=${t},v1=${sign(t, body)}` }, body);
}

const eventOf: Partial<Record<SimPayment["status"], string>> = {
  succeeded: "payment_intent.succeeded",
  authorized: "payment_intent.amount_capturable_updated",
  declined: "payment_intent.payment_failed",
  canceled: "payment_intent.canceled",
};

/** Webhook after a change of a card payment. */
export const notifyStripe = (deliver: Deliver, p: SimPayment) =>
  send(deliver, {
    type: p.refunded > 0 ? "charge.refunded" : (eventOf[p.status] ?? "payment_intent.processing"),
    ref: p.ref,
    facts: simulatedFacts(p),
  });

/** Webhook about a bill or a subscription, in the shape of a Stripe event. */
export const notifyBilling = (deliver: Deliver, type: string, object: Record<string, unknown>) =>
  send(deliver, { type, data: { object } });
