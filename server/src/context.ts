import type { Billing } from "./billing/types.ts";
import type { Sql } from "./db.ts";
import type { ProviderName } from "./payments/rows.ts";
import type { Provider } from "./providers/types.ts";
import type { Customer } from "./simulators/customer.ts";
import type { SimBank } from "./simulators/store.ts";

/** Everything the payment code needs from outside. Tests build one with their own database. */
export type Context = {
  sql: Sql;
  providers: Record<ProviderName, Provider>;
  billing: Billing;
  bank: SimBank;
  /** The customer's side of a payment, for the simulators, the lab and the tests. */
  customer: Customer;
  /** True when cards run through the stand-in because no Stripe test key is set. */
  stripeSimulated: boolean;
};
