// Puts the pieces together. Stripe is real (test mode) when a key is set; SBP and VietQR always talk
// to the simulators, through the same requests the real companies would get.
import { createHmac } from "node:crypto";
import { simulatedBilling } from "./billing/simulated.ts";
import { stripeBilling } from "./billing/stripe.ts";
import type { Context } from "./context.ts";
import type { Sql } from "./db.ts";
import { config } from "./env.ts";
import { receive } from "./payments/inbox.ts";
import type { ProviderName } from "./payments/rows.ts";
import { payosProvider } from "./providers/payos.ts";
import { stripeProvider } from "./providers/stripe.ts";
import { simulatedStripe } from "./providers/stripe-simulated.ts";
import { yookassaProvider } from "./providers/yookassa.ts";
import { makeCustomer } from "./simulators/customer.ts";
import { payosSimulator } from "./simulators/payos.ts";
import { type Deliver, SimBank } from "./simulators/store.ts";
import { yookassaSimulator } from "./simulators/yookassa.ts";

export function wire(sql: Sql, { publicUrl = config.publicUrl, stripeSimulated = !config.stripeSecret } = {}): Context {
  const bank = new SimBank(sql);
  const payosKey = createHmac("sha256", config.appSecret).update("payos").digest("hex");
  const returnUrl = `${publicUrl}/`;
  const yookassa = yookassaSimulator(bank, () => publicUrl);
  const payos = payosSimulator(bank, payosKey, () => publicUrl);

  const deliver: Deliver = (provider, headers, body) => receive(ctx, provider as ProviderName, new Headers(headers), body);
  const simulated = simulatedBilling(bank, deliver);

  const ctx: Context = {
    sql,
    bank,
    stripeSimulated,
    billing: stripeSimulated ? simulated : stripeBilling,
    providers: {
      stripe: stripeSimulated ? simulatedStripe(bank) : stripeProvider,
      yookassa: yookassaProvider(async (path, init) => yookassa.request(path, init), returnUrl),
      payos: payosProvider(async (path, init) => payos.request(path, init), payosKey, returnUrl, {
        async send(ref, amount, key) {
          const { id, payment } = await bank.refund("payos", ref, amount, key);
          return { ref: id, refunded: payment.refunded };
        },
        total: async (ref) => (await bank.get("payos", ref))?.refunded ?? 0,
      }),
    },
    customer: makeCustomer({ bank, deliver, payosKey, stripeSimulated, activate: simulated.activate }),
  };
  return ctx;
}
