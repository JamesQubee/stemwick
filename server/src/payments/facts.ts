// The payment state machine.
//
// Providers repeat webhooks, deliver them late and out of order. Code that moves a payment from
// state to state on each event breaks on exactly that. Here an event only adds facts ("20.00 was
// captured", "5.00 was refunded"), facts merge the same way in any order and any number of times,
// and the state is computed from the facts. So late, repeated and shuffled events are not special
// cases: there is nothing to handle.

export const paymentStates = [
  "created",
  "requires_action",
  "processing",
  "authorized",
  "paid",
  "partially_refunded",
  "refunded",
  "failed",
  "canceled",
  "expired",
] as const;
export type PaymentState = (typeof paymentStates)[number];

type AttemptStatus = "created" | "requires_action" | "processing" | "failed";

/** Where the customer's latest attempt stands. A later attempt replaces an earlier one. */
export type Attempt = { at: number; status: AttemptStatus; code?: string };

export type Facts = {
  /** Minor units the bank has put on hold, at their highest. */
  authorized: number;
  /** Minor units actually taken, at their highest. */
  captured: number;
  /** Minor units given back, at their highest. */
  refunded: number;
  closed: null | "canceled" | "expired";
  attempt: Attempt;
};

export const noFacts: Facts = {
  authorized: 0,
  captured: 0,
  refunded: 0,
  closed: null,
  attempt: { at: 0, status: "created" },
};

const attemptRank: Record<AttemptStatus, number> = { created: 0, requires_action: 1, processing: 2, failed: 3 };

function laterAttempt(a: Attempt, b: Attempt): Attempt {
  if (a.at !== b.at) return a.at > b.at ? a : b;
  if (a.status !== b.status) return attemptRank[a.status] > attemptRank[b.status] ? a : b;
  // Same moment, same status: pick by code so that the result does not depend on the order.
  return (a.code ?? "") >= (b.code ?? "") ? a : b;
}

/** Commutative, associative and idempotent: see tests/facts.test.ts. */
export function merge(a: Facts, b: Facts): Facts {
  return {
    authorized: Math.max(a.authorized, b.authorized),
    captured: Math.max(a.captured, b.captured),
    refunded: Math.max(a.refunded, b.refunded),
    // "canceled" is a decision, "expired" is a timeout; the decision wins.
    closed: a.closed === "canceled" || b.closed === "canceled" ? "canceled" : (a.closed ?? b.closed),
    attempt: laterAttempt(a.attempt, b.attempt),
  };
}

export function stateOf(f: Facts): PaymentState {
  // Money beats everything else: if it was taken, the payment is paid, even when the QR code had
  // expired by then. What to do with such a payment is decided in settle.ts.
  if (f.captured > 0) {
    if (f.refunded >= f.captured) return "refunded";
    return f.refunded > 0 ? "partially_refunded" : "paid";
  }
  if (f.closed) return f.closed;
  if (f.authorized > 0) return "authorized";
  return f.attempt.status;
}

/** The customer has nothing left to do and the shop knows the outcome. */
export function isSettled(s: PaymentState): boolean {
  return s === "authorized" || holdsMoney(s) || s === "canceled" || s === "expired";
}

export function holdsMoney(s: PaymentState): boolean {
  return s === "paid" || s === "partially_refunded" || s === "refunded";
}

export function parseFacts(value: unknown): Facts {
  return merge(noFacts, { ...noFacts, ...(value as Partial<Facts> | null) });
}
