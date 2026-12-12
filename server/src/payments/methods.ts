import type { Currency, Method, OrderRow, ProviderName, Region } from "./rows.ts";

// Which ways to pay exist where. The app asks for this list, so a new method or a new country is a
// server change and needs no store release.

export const currencyOf: Record<Region, Currency> = { EU: "EUR", US: "USD", RU: "RUB", VN: "VND" };

type Offer = { method: Method; provider: ProviderName; hold: boolean; kinds: OrderRow["kind"][] };

const all: OrderRow["kind"][] = ["shop", "class", "plan"];
const card: Offer = { method: "card", provider: "stripe", hold: true, kinds: all };
const apple: Offer = { method: "apple_pay", provider: "stripe", hold: true, kinds: all };
const google: Offer = { method: "google_pay", provider: "stripe", hold: true, kinds: all };
/** Bank debits and "pay later" take the money at once: they can neither hold a deposit nor renew. */
const now = (method: Method, provider: ProviderName = "stripe"): Offer => ({
  method,
  provider,
  hold: false,
  kinds: ["shop", "class"],
});

const offers: Record<Region, Offer[]> = {
  EU: [apple, google, card, now("ideal"), now("bancontact"), now("klarna")],
  US: [apple, google, card, now("klarna")],
  RU: [now("sbp", "yookassa")],
  VN: [now("vietqr", "payos")],
};

export function methodsFor(region: Region, kind: OrderRow["kind"]): Offer[] {
  return offers[region].filter((o) => o.kinds.includes(kind));
}

export function offerOf(region: Region, kind: OrderRow["kind"], method: Method): Offer | undefined {
  return methodsFor(region, kind).find((o) => o.method === method);
}
