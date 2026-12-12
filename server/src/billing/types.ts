import type { OrderRow, PaymentRow } from "../payments/rows.ts";
import type { Created } from "../providers/types.ts";

export type PlanStatus = "incomplete" | "active" | "past_due" | "paused" | "canceled";

export type PlanRow = {
  id: string;
  user_id: string;
  order_id: string;
  size: "s" | "m" | "l";
  every_weeks: 1 | 2 | 4;
  currency: string;
  amount: number;
  status: PlanStatus;
  provider_ref: string | null;
  clock_ref: string | null;
  clock_at: Date | null;
  period_end: Date | null;
  skip_next: boolean;
  card_label: string | null;
  checked_at: Date | null;
  created_at: Date;
  updated_at: Date;
};

export type PlanAction = "skip" | "pause" | "resume" | "cancel";

/** What the billing company says about a subscription right now. */
export type BillingState = {
  status: PlanStatus;
  periodEnd: Date | null;
  clockAt: Date | null;
  skipNext: boolean;
  cardLabel: string | null;
};

/** One bill, as far as the shop cares. */
export type Bill = {
  id: string;
  subscription: string;
  /** The first bill is paid in the checkout, all later ones are renewals. */
  first: boolean;
  due: number;
  paid: number;
  currency: string;
  attempts: number;
  periodStart: Date;
  createdAt: Date;
};

/**
 * The company that keeps the calendar and charges the saved card. Every demo subscription has its own
 * clock, so a visitor can jump to the next charge instead of waiting a week.
 */
export interface Billing {
  open(plan: PlanRow, payment: PaymentRow, order: OrderRow, key: string): Promise<Created & { subscription: string; clock: string }>;
  state(plan: PlanRow): Promise<BillingState>;
  change(plan: PlanRow, action: PlanAction): Promise<void>;
  moveClock(plan: PlanRow, to: Date): Promise<void>;
  clockBusy(plan: PlanRow): Promise<boolean>;
  /** Lab: replaces the saved card with a test card. */
  useCard(plan: PlanRow, card: "good" | "declining"): Promise<void>;
  /** What the app needs to pay an overdue bill with another card; null if nothing is overdue. */
  overdue(plan: PlanRow): Promise<{ bill: string; amount: number; clientSecret: string | null } | null>;
  /** Charges the overdue bill to the saved card. */
  payOverdue(plan: PlanRow): Promise<void>;
  /** The latest bills, to find those whose webhook never came. */
  bills(plan: PlanRow): Promise<Bill[]>;
  /** All renewals charged so far, by the company's own books. */
  renewalsPaid(plan: PlanRow): Promise<number>;
}

const subscriptionOf = (invoice: any): string | undefined => {
  const sub = invoice.parent?.subscription_details?.subscription;
  return typeof sub === "string" ? sub : sub?.id;
};

/** An invoice in Stripe's shape; null if it is not for a subscription. */
export function billOf(invoice: any): Bill | null {
  const subscription = subscriptionOf(invoice);
  return subscription
    ? {
        id: invoice.id,
        subscription,
        first: invoice.billing_reason === "subscription_create",
        due: invoice.amount_due,
        paid: invoice.amount_paid,
        currency: String(invoice.currency).toUpperCase(),
        attempts: invoice.attempt_count,
        periodStart: new Date(invoice.period_start * 1000),
        createdAt: new Date(invoice.created * 1000),
      }
    : null;
}

/** Reads the bill or the subscription id out of a billing webhook. */
export function readBillingEvent(payload: unknown): { subscription: string; bill: Bill | null } | null {
  const o = (payload as { data?: { object?: any } }).data?.object;
  if (!o) return null;
  if (o.object === "subscription") return { subscription: o.id, bill: null };
  const bill = o.object === "invoice" ? billOf(o) : null;
  return bill && { subscription: bill.subscription, bill };
}
