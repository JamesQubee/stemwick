import Stripe from "stripe";
import { config } from "../env.ts";
import type { Facts } from "../payments/facts.ts";
import type { Method, OrderRow, PaymentRow } from "../payments/rows.ts";
import { BadSignature, type Created, type Provider, type ProviderEvent, ProviderRefusal } from "./types.ts";

let client: Stripe | undefined;

export function stripe(): Stripe {
  if (!config.stripeSecret) throw new Error("STRIPE_SECRET_KEY is not set.");
  return (client ??= new Stripe(config.stripeSecret, { maxNetworkRetries: 2, timeout: 20_000 }));
}

type AllowedType = NonNullable<Stripe.PaymentIntentCreateParams["allowed_payment_method_types"]>[number];

/** Wallets are cards to Stripe: the sheet decides how the card number gets there. */
const allowed: Partial<Record<Method, AllowedType>> = {
  card: "card",
  apple_pay: "card",
  google_pay: "card",
  ideal: "ideal",
  bancontact: "bancontact",
  klarna: "klarna",
};

export function factsOfIntent(pi: Stripe.PaymentIntent, at: number): Partial<Facts> {
  const charge = typeof pi.latest_charge === "object" ? pi.latest_charge : null;
  const facts: Partial<Facts> = {
    captured: pi.status === "succeeded" ? pi.amount_received : 0,
    refunded: charge?.amount_refunded ?? 0,
  };
  switch (pi.status) {
    case "requires_capture":
      facts.authorized = pi.amount_capturable;
      break;
    case "canceled":
      facts.closed = pi.cancellation_reason === "automatic" ? "expired" : "canceled";
      break;
    case "processing":
      facts.attempt = { at, status: "processing" };
      break;
    case "requires_action":
    case "requires_confirmation":
      facts.attempt = { at, status: "requires_action" };
      break;
    case "requires_payment_method": {
      const error = pi.last_payment_error;
      facts.attempt = error
        ? { at, status: "failed", code: error.decline_code ?? error.code ?? "declined" }
        : { at, status: "created" };
      break;
    }
  }
  return facts;
}

function refuse(error: unknown): never {
  if (error instanceof Stripe.errors.StripeError && (error.statusCode ?? 500) < 500 && error.statusCode !== 429) {
    throw new ProviderRefusal(error.code ?? error.type, error.message);
  }
  throw error;
}

export const stripeProvider: Provider = {
  name: "stripe",

  async create(payment: PaymentRow, order: OrderRow, key: string): Promise<Created> {
    const type = allowed[payment.method];
    if (!type) throw new ProviderRefusal("method_unknown", `Stripe cannot take ${payment.method}`);
    const pi = await stripe()
      .paymentIntents.create(
        {
          amount: payment.amount,
          currency: payment.currency.toLowerCase(),
          allowed_payment_method_types: [type],
          capture_method: payment.capture,
          description: `Stemwick order SW-${order.number}`,
          metadata: { payment_id: payment.id, order: `SW-${order.number}`, user_id: payment.user_id },
        },
        { idempotencyKey: key },
      )
      .catch(refuse);
    return {
      ref: pi.id,
      action: { type: "stripe", clientSecret: pi.client_secret! },
      facts: factsOfIntent(pi, Date.now()),
    };
  },

  async look(ref) {
    const pi = await stripe().paymentIntents.retrieve(ref, { expand: ["latest_charge"] });
    return factsOfIntent(pi, Date.now());
  },

  async refund(ref, _payment, amount, key) {
    const refund = await stripe()
      .refunds.create({ payment_intent: ref, amount }, { idempotencyKey: key })
      .catch(refuse);
    return { ref: refund.id, facts: await this.look(ref) };
  },

  async capture(ref, amount, key) {
    const pi = await stripe()
      .paymentIntents.capture(ref, { amount_to_capture: amount, expand: ["latest_charge"] }, { idempotencyKey: key })
      .catch(refuse);
    return factsOfIntent(pi, Date.now());
  },

  async cancel(ref, key) {
    const pi = await stripe().paymentIntents.cancel(ref, {}, { idempotencyKey: key }).catch(refuse);
    return factsOfIntent(pi, Date.now());
  },

  async verify(headers, body): Promise<ProviderEvent | null> {
    if (!config.stripeWebhookSecret) throw new BadSignature("STRIPE_WEBHOOK_SECRET is not set");
    let event: Stripe.Event;
    try {
      event = await stripe().webhooks.constructEventAsync(
        body,
        headers.get("stripe-signature") ?? "",
        config.stripeWebhookSecret,
      );
    } catch (error) {
      throw new BadSignature((error as Error).message);
    }
    return reduceEvent(event);
  },

  async read({ payload }) {
    const event = payload as Stripe.Event;
    const at = event.created * 1000;
    switch (event.data.object.object) {
      case "payment_intent":
        return factsOfIntent(event.data.object, at);
      case "charge": {
        const charge = event.data.object;
        // A charge says how much was taken and given back, whichever of the two events comes first.
        return charge.captured ? { captured: charge.amount_captured, refunded: charge.amount_refunded } : {};
      }
      default:
        return null;
    }
  },
};

const idOf = (value: string | { id: string } | null | undefined) =>
  typeof value === "string" ? value : (value?.id ?? null);

export function reduceEvent(event: Stripe.Event): ProviderEvent | null {
  const object = event.data.object;
  const about = { id: event.id, type: event.type as string, payload: event };
  if (event.type.startsWith("payment_intent.") && object.object === "payment_intent") {
    return { ...about, ref: object.id };
  }
  if (event.type === "charge.refunded" && object.object === "charge") {
    return { ...about, ref: idOf(object.payment_intent) };
  }
  if (event.type.startsWith("invoice.") || event.type.startsWith("customer.subscription.")) {
    return { ...about, ref: null };
  }
  return null;
}
