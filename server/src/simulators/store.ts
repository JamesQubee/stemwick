// Shared state of the payment simulators: a tiny bank account per payment. Each simulator dresses
// these rows up in the request and response format of the company it stands in for.
import { randomBytes } from "node:crypto";
import type { Sql } from "../db.ts";

export type SimPayment = {
  ref: string;
  provider: string;
  request_key: string;
  amount: number;
  currency: string;
  capture: "automatic" | "manual";
  status: "pending" | "processing" | "authorized" | "succeeded" | "declined" | "canceled" | "expired";
  authorized: number;
  captured: number;
  refunded: number;
  code: string | null;
  meta: Record<string, unknown>;
  created_at: Date;
  expires_at: Date | null;
  attempt_at: Date;
};

export const simId = (prefix: string) => prefix + randomBytes(12).toString("hex");

export class SimRefusal extends Error {}

/** Sends a webhook to the shop the way the company would: over HTTP, with its own headers. */
export type Deliver = (provider: string, headers: Record<string, string>, body: string) => Promise<void>;

export class SimBank {
  readonly sql: Sql;
  constructor(sql: Sql) {
    this.sql = sql;
  }

  /** The same request key returns the first payment, as the real APIs do. */
  async open(p: {
    ref: string;
    provider: string;
    key: string;
    amount: number;
    currency: string;
    capture?: string;
    meta?: Record<string, unknown>;
    expiresAt?: Date;
  }): Promise<SimPayment> {
    const [row] = await this.sql<SimPayment[]>`
      insert into sim_payments (ref, provider, request_key, amount, currency, capture, meta, expires_at)
      values (${p.ref}, ${p.provider}, ${p.key}, ${p.amount}, ${p.currency}, ${p.capture ?? "automatic"},
              ${this.sql.json((p.meta ?? {}) as never)}, ${p.expiresAt ?? null})
      on conflict (provider, request_key) do update set request_key = excluded.request_key
      returning *`;
    return row!;
  }

  async get(provider: string, ref: string): Promise<SimPayment | undefined> {
    const [row] = await this.sql<SimPayment[]>`
      update sim_payments set status = case
          when status = 'pending' and expires_at < now() then 'expired' else status end
      where provider = ${provider} and ref = ${ref} returning *`;
    return row;
  }

  /** The customer presses "Pay" in their bank. [late] lets a payment through after its deadline. */
  async pay(provider: string, ref: string, late = false): Promise<SimPayment | undefined> {
    await this.get(provider, ref);
    const [row] = await this.sql<SimPayment[]>`
      update sim_payments set
        status = case when capture = 'manual' then 'authorized' else 'succeeded' end,
        authorized = case when capture = 'manual' then amount else 0 end,
        captured = case when capture = 'manual' then 0 else amount end,
        code = null, attempt_at = clock_timestamp()
      where provider = ${provider} and ref = ${ref}
        and (status in ('pending', 'processing', 'declined') or (${late} and status = 'expired'))
      returning *`;
    return row;
  }

  /** The bank wants the customer to confirm the payment (3-D Secure). */
  async challenge(provider: string, ref: string): Promise<SimPayment | undefined> {
    const [row] = await this.sql<SimPayment[]>`
      update sim_payments set status = 'processing', attempt_at = clock_timestamp()
      where provider = ${provider} and ref = ${ref} and status in ('pending', 'declined') returning *`;
    return row;
  }

  async decline(provider: string, ref: string, code: string): Promise<SimPayment | undefined> {
    const [row] = await this.sql<SimPayment[]>`
      update sim_payments set status = 'declined', code = ${code}, attempt_at = clock_timestamp()
      where provider = ${provider} and ref = ${ref} and status in ('pending', 'processing', 'declined') returning *`;
    return row;
  }

  async capture(provider: string, ref: string, amount: number): Promise<SimPayment | undefined> {
    const [row] = await this.sql<SimPayment[]>`
      update sim_payments set status = 'succeeded', captured = ${amount}
      where provider = ${provider} and ref = ${ref} and status in ('authorized', 'succeeded') returning *`;
    return row;
  }

  async cancel(provider: string, ref: string): Promise<SimPayment | undefined> {
    const [row] = await this.sql<SimPayment[]>`
      update sim_payments set status = 'canceled', authorized = 0
      where provider = ${provider} and ref = ${ref} and captured = 0 returning *`;
    return row;
  }

  async expire(provider: string, ref: string): Promise<void> {
    await this.sql`
      update sim_payments set expires_at = now() - interval '1 second'
      where provider = ${provider} and ref = ${ref} and status = 'pending'`;
  }

  async refund(provider: string, ref: string, amount: number, key: string): Promise<{ id: string; payment: SimPayment }> {
    const out = await this.sql.begin(async (tx) => {
      const [p] = await tx<SimPayment[]>`
        select * from sim_payments where provider = ${provider} and ref = ${ref} for update`;
      if (!p) throw new SimRefusal("not_found");
      const [again] = await tx`select ref from sim_refunds where payment_ref = ${ref} and request_key = ${key}`;
      if (again) return { id: again.ref as string, payment: p };
      if (p.refunded + amount > p.captured) throw new SimRefusal("refund_exceeds_payment");
      const id = simId("rf_");
      await tx`insert into sim_refunds (ref, payment_ref, request_key, amount) values (${id}, ${ref}, ${key}, ${amount})`;
      const [after] = await tx<SimPayment[]>`
        update sim_payments set refunded = refunded + ${amount} where ref = ${ref} returning *`;
      return { id, payment: after! };
    });
    return out as { id: string; payment: SimPayment };
  }
}
