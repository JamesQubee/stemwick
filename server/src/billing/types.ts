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
  /** All renewals charged so far, by the company's own books. */
  renewalsPaid(plan: PlanRow): Promise<number>;
}

/** Reads the bill or the subscription id out of a billing webhook. */
export function readBillingEvent(payload: unknown): { subscription: string; bill: Bill | null } | null {
  const o = (payload as { data?: { object?: any } }).data?.object;
  if (!o) return null;
  if (o.object === "subscription") return { subscription: o.id, bill: null };
  if (o.object !== "invoice") return null;
  const sub = o.parent?.subscription_details?.subscription;
  const subscription: string | undefined = typeof sub === "string" ? sub : sub?.id;
  if (!subscription) return null;
  return {
    subscription,
    bill: {
      id: o.id,
      subscription,
      first: o.billing_reason === "subscription_create",
      due: o.amount_due,
      paid: o.amount_paid,
      currency: String(o.currency).toUpperCase(),
      attempts: o.attempt_count,
      periodStart: new Date(o.period_start * 1000),
      createdAt: new Date(o.created * 1000),
    },
  };
}
