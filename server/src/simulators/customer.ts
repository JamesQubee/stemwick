// The customer's side of a payment: what a person does with a card or in a bank app. The simulated
// bank pages, the payment lab and the tests act through this.
import type { PaymentRow } from "../payments/rows.ts";
import { stripe } from "../providers/stripe.ts";
import { notifyStripe } from "../providers/stripe-simulated.ts";
import { notifyPayos } from "./payos.ts";
import type { Deliver, SimBank, SimPayment } from "./store.ts";
import { notifyYookassa } from "./yookassa.ts";

export type TestCard = "good" | "declined" | "challenge";

export interface Customer {
  payByCard(payment: PaymentRow, card: TestCard): Promise<void>;
  /** [late]: the bank lets the transfer through although the code has expired. */
  payByQr(payment: Pick<PaymentRow, "provider" | "provider_ref">, late?: boolean): Promise<boolean>;
  /** SBP only: a VietQR transfer is simply not made, and the code stays payable until it expires. */
  refuseQr(payment: Pick<PaymentRow, "provider" | "provider_ref">): Promise<boolean>;
  letQrExpire(payment: PaymentRow): Promise<void>;
}

type Wiring = { bank: SimBank; deliver: Deliver; payosKey: string; stripeSimulated: boolean; activate(subscription: string): Promise<void> };

const stripeCards: Record<TestCard, string> = {
  good: "pm_card_visa",
  declined: "pm_card_visa_chargeDeclined",
  challenge: "pm_card_authenticationRequired",
};

export function makeCustomer({ bank, deliver, payosKey, stripeSimulated, activate }: Wiring): Customer {
  const notify = (p: SimPayment) =>
    p.provider === "payos" ? notifyPayos(deliver, p, payosKey) : p.provider === "yookassa" ? notifyYookassa(deliver, p) : notifyStripe(deliver, p);

  return {
    async payByCard({ provider_ref }, card) {
      const ref = provider_ref!;
      if (!stripeSimulated) {
        await stripe()
          .paymentIntents.confirm(ref, { payment_method: stripeCards[card], return_url: "https://example.com/return" })
          .catch((error: { type?: string }) => {
            if (error.type !== "StripeCardError") throw error;
          });
        return;
      }
      const p =
        card === "good"
          ? await bank.pay("stripe", ref)
          : card === "declined"
            ? await bank.decline("stripe", ref, "generic_decline")
            : await bank.challenge("stripe", ref);
      if (!p) return;
      await notify(p);
      if (p.status === "succeeded" && typeof p.meta.subscription === "string") await activate(p.meta.subscription);
    },

    async payByQr({ provider, provider_ref }, late = false) {
      const p = await bank.pay(provider, provider_ref!, late);
      if (p) await notify(p);
      return Boolean(p);
    },

    async refuseQr({ provider, provider_ref }) {
      if (provider === "payos") return false;
      const p = await bank.decline(provider, provider_ref!, "insufficient_funds");
      if (p) await notify(p);
      return Boolean(p);
    },

    letQrExpire: ({ provider, provider_ref }) => bank.expire(provider, provider_ref!),
  };
}
