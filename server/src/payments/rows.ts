import type { PaymentState } from "./facts.ts";

export type Region = "EU" | "US" | "RU" | "VN";
export type Currency = "EUR" | "USD" | "RUB" | "VND";
export type ProviderName = "stripe" | "yookassa" | "payos";
export type Method = "card" | "apple_pay" | "google_pay" | "ideal" | "bancontact" | "klarna" | "sbp" | "vietqr";

export type OrderRow = {
  id: string;
  number: number;
  user_id: string;
  kind: "shop" | "plan" | "class";
  region: Region;
  currency: Currency;
  amount: number;
  status: "open" | "confirmed" | "canceled" | "refunded";
  lines: OrderLine[];
  detail: Record<string, unknown>;
  created_at: Date;
  confirmed_at: Date | null;
};

export type OrderLine = { item: string; qty: number; unit: number };

/** What the app has to show next. */
export type Action =
  | { type: "stripe"; clientSecret: string; customerId?: string; customerSession?: string }
  | { type: "qr"; payload: string; url: string; simulated: true }
  | { type: "redirect"; url: string; simulated: true }
  | { type: "sim_card"; ref: string };

export type PaymentRow = {
  id: string;
  order_id: string;
  user_id: string;
  provider: ProviderName;
  method: Method;
  currency: Currency;
  amount: number;
  capture: "automatic" | "manual";
  state: PaymentState;
  facts: unknown;
  request_key: string;
  provider_ref: string | null;
  action: Action | null;
  error_code: string | null;
  surplus: boolean;
  expires_at: Date | null;
  checked_at: Date | null;
  created_at: Date;
  updated_at: Date;
};
