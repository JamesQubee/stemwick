import type { Facts } from "../payments/facts.ts";
import type { Action, OrderRow, PaymentRow, ProviderName } from "../payments/rows.ts";

/** A verified webhook, reduced to what the inbox needs. */
export type ProviderEvent = {
  id: string;
  type: string;
  /** The provider's id of the payment it is about, if it is about one. */
  ref: string | null;
  payload: unknown;
  /**
   * The message is not signed, so anyone could have sent it. It only means "look at this payment
   * again" and is followed every time it comes: if a repeat were dropped, a forged message sent in
   * advance would silence the real one.
   */
  unsigned?: true;
};

export type Created = { ref: string; action: Action; facts: Partial<Facts>; expiresAt?: Date };

/**
 * One payment company. The rest of the server knows nothing else about it, so adding a company means
 * writing this interface once and adding its methods to payments/methods.ts.
 *
 * Every call that moves money takes a [key]; repeating a call with the same key must not repeat the
 * movement. All three real APIs behind these adapters support that.
 */
export interface Provider {
  readonly name: ProviderName;
  create(payment: PaymentRow, order: OrderRow, key: string): Promise<Created>;
  /** Asks the provider for the truth, for when a webhook is late or lost. */
  look(ref: string): Promise<Partial<Facts>>;
  refund(ref: string, payment: PaymentRow, amount: number, key: string): Promise<{ ref: string; facts: Partial<Facts> }>;
  capture(ref: string, amount: number, key: string): Promise<Partial<Facts>>;
  /** Releases a hold or closes an unpaid payment. */
  cancel(ref: string, key: string): Promise<Partial<Facts>>;
  /** Throws if the message is not genuine. Returns null for events this shop does not use. */
  verify(headers: Headers, body: string): Promise<ProviderEvent | null>;
  /** The facts an event carries. May ask the provider when the event alone cannot be trusted. */
  read(event: { type: string; ref: string | null; payload: unknown }): Promise<Partial<Facts> | null>;
}

/** The provider refused for good; the same request will never succeed. */
export class ProviderRefusal extends Error {
  readonly code: string;
  constructor(code: string, message: string) {
    super(message);
    this.code = code;
  }
}

export class BadSignature extends Error {}
