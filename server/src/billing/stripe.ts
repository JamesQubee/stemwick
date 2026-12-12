import type Stripe from "stripe";
import { ApiError } from "../errors.ts";
import { factsOfIntent, stripe } from "../providers/stripe.ts";
import { type Billing, type BillingState, billOf, type PlanRow, type PlanStatus } from "./types.ts";

const productId = "stemwick_weekly_flowers";
const seconds = (d: Date) => Math.floor(d.getTime() / 1000);
const idOf = (v: string | { id: string } | null | undefined) => (typeof v === "string" ? v : (v?.id ?? null));

async function ensureProduct(): Promise<string> {
  try {
    await stripe().products.create({ id: productId, name: "Stemwick weekly flowers" });
  } catch (error) {
    if ((error as { code?: string }).code !== "resource_already_exists") throw error;
  }
  return productId;
}

function statusOf(sub: Stripe.Subscription): PlanStatus {
  if (sub.status === "canceled" || sub.status === "incomplete_expired") return "canceled";
  if (sub.status === "past_due" || sub.status === "unpaid") return "past_due";
  if (sub.status === "incomplete") return "incomplete";
  return sub.pause_collection ? "paused" : "active";
}

async function overdueInvoice(plan: PlanRow): Promise<Stripe.Invoice | undefined> {
  const list = await stripe().invoices.list({
    subscription: plan.provider_ref!,
    status: "open",
    limit: 1,
    expand: ["data.confirmation_secret"],
  });
  return list.data[0];
}

export const stripeBilling: Billing = {
  async open(plan, _payment, order, key) {
    const s = stripe();
    const clock = await s.testHelpers.testClocks.create(
      { frozen_time: seconds(new Date()), name: `SW-${order.number}` },
      { idempotencyKey: `${key}_clock` },
    );
    const customer = await s.customers.create(
      { test_clock: clock.id, name: `Guest SW-${order.number}`, metadata: { user_id: order.user_id } },
      { idempotencyKey: `${key}_customer` },
    );
    const sub = await s.subscriptions.create(
      {
        customer: customer.id,
        items: [
          {
            price_data: {
              currency: plan.currency.toLowerCase(),
              product: await ensureProduct(),
              unit_amount: plan.amount,
              recurring: { interval: "week", interval_count: plan.every_weeks },
            },
          },
        ],
        // The first bill is paid in the app like any other checkout; the card is kept for the next.
        payment_behavior: "default_incomplete",
        payment_settings: { save_default_payment_method: "on_subscription", payment_method_types: ["card"] },
        metadata: { plan_id: plan.id, user_id: order.user_id, order: `SW-${order.number}` },
        expand: ["latest_invoice.confirmation_secret", "latest_invoice.payments"],
      },
      { idempotencyKey: `${key}_subscription` },
    );
    const invoice = sub.latest_invoice as Stripe.Invoice;
    const ref = idOf(invoice.payments?.data[0]?.payment.payment_intent);
    const clientSecret = invoice.confirmation_secret?.client_secret;
    if (!ref || !clientSecret) throw new Error("the first invoice has no payment");
    const pi = await s.paymentIntents.retrieve(ref);
    return {
      ref,
      subscription: sub.id,
      clock: clock.id,
      action: { type: "stripe", clientSecret, customerId: customer.id },
      facts: factsOfIntent(pi, Date.now()),
    };
  },

  async state(plan): Promise<BillingState> {
    const sub = await stripe().subscriptions.retrieve(plan.provider_ref!, { expand: ["default_payment_method", "test_clock"] });
    const card = typeof sub.default_payment_method === "object" ? sub.default_payment_method?.card : null;
    const clock = typeof sub.test_clock === "object" ? sub.test_clock : null;
    const end = sub.items.data[0]?.current_period_end;
    return {
      status: statusOf(sub),
      periodEnd: end ? new Date(end * 1000) : null,
      clockAt: clock ? new Date(clock.frozen_time * 1000) : null,
      skipNext: sub.status === "trialing",
      cardLabel: card ? `${card.brand} ${card.last4}` : null,
    };
  },

  async change(plan, action) {
    const s = stripe();
    const ref = plan.provider_ref!;
    if (action === "skip") {
      // Moves the next charge one delivery later without charging or crediting anything now.
      const next = seconds(plan.period_end!) + plan.every_weeks * 7 * 86_400;
      await s.subscriptions.update(ref, { trial_end: next, proration_behavior: "none" });
    } else if (action === "pause") {
      await s.subscriptions.update(ref, { pause_collection: { behavior: "void" } });
    } else if (action === "resume") {
      await s.subscriptions.update(ref, { pause_collection: "" });
    } else {
      await s.subscriptions.cancel(ref);
    }
  },

  async moveClock(plan, to) {
    await stripe()
      .testHelpers.testClocks.advance(plan.clock_ref!, { frozen_time: seconds(to) })
      .catch(async (error) => {
        // Two presses at once: the second finds the clock already moving.
        if (await this.clockBusy(plan)) throw new ApiError(409, "clock_busy");
        throw error;
      });
  },

  async clockBusy(plan) {
    return (await stripe().testHelpers.testClocks.retrieve(plan.clock_ref!)).status === "advancing";
  },

  async useCard(plan, card) {
    const s = stripe();
    const sub = await s.subscriptions.retrieve(plan.provider_ref!);
    const pm = await s.paymentMethods.attach(card === "good" ? "pm_card_visa" : "pm_card_chargeCustomerFail", {
      customer: idOf(sub.customer)!,
    });
    await s.subscriptions.update(plan.provider_ref!, { default_payment_method: pm.id });
  },

  async overdue(plan) {
    const invoice = await overdueInvoice(plan);
    if (!invoice) return null;
    return { bill: invoice.id!, amount: invoice.amount_due, clientSecret: invoice.confirmation_secret?.client_secret ?? null };
  },

  async payOverdue(plan) {
    const invoice = await overdueInvoice(plan);
    if (invoice) await stripe().invoices.pay(invoice.id!, {}, { idempotencyKey: `pay_${invoice.id}_${invoice.attempt_count}` });
  },

  async bills(plan) {
    const list = await stripe().invoices.list({ subscription: plan.provider_ref!, limit: 12 });
    return list.data.map(billOf).filter((b) => b !== null);
  },

  async renewalsPaid(plan) {
    const list = await stripe().invoices.list({ subscription: plan.provider_ref!, status: "paid", limit: 100 });
    return list.data.filter((i) => i.billing_reason !== "subscription_create").reduce((sum, i) => sum + i.amount_paid, 0);
  },
};
