// The page behind a QR code: a pretend bank where the visitor presses "Pay" or "Refuse", on this
// device or on a phone that scanned the code. It says in large letters that it is a simulator.
import { Hono } from "hono";
import { html } from "hono/html";
import type { Context } from "../context.ts";
import type { SimPayment } from "./store.ts";

const providerOf: Record<string, "yookassa" | "payos"> = { sbp: "yookassa", vietqr: "payos" };

const words = {
  ru: {
    title: "Демо-банк",
    sim: "Симулятор: настоящих денег и настоящего банка здесь нет",
    to: "Получатель",
    pay: "Оплатить",
    refuse: "Отказаться",
    succeeded: "Оплачено. Вернитесь в приложение: букет уже распускается.",
    declined: "Платёж отклонён. В приложении можно попробовать ещё раз.",
    expired: "Срок QR-кода истёк.",
    canceled: "Этот счёт закрыт магазином.",
    late: "Оплатить всё равно",
  },
  en: {
    title: "Demo bank",
    sim: "Simulator: no real money and no real bank here",
    to: "To",
    pay: "Pay",
    refuse: "Refuse",
    succeeded: "Paid. Go back to the app: the bouquet is opening.",
    declined: "The payment was refused. You can try again in the app.",
    expired: "This QR code has expired.",
    canceled: "The shop has closed this bill.",
    late: "Pay anyway",
  },
};

const amountOf = (p: SimPayment, lang: "ru" | "en") =>
  new Intl.NumberFormat(lang, { style: "currency", currency: p.currency, maximumFractionDigits: p.currency === "VND" ? 0 : 2 }).format(
    p.currency === "VND" ? p.amount : p.amount / 100,
  );

function page(p: SimPayment, lang: "ru" | "en") {
  const t = words[lang];
  const open = p.status === "pending" || p.status === "processing";
  const message = open ? null : (t[p.status as "succeeded" | "declined" | "expired" | "canceled"] ?? t.declined);
  return html`<!doctype html>
    <html lang="${lang}">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <meta name="robots" content="noindex" />
        <title>${t.title}</title>
        <style>
          * { box-sizing: border-box; }
          body { margin: 0; min-height: 100dvh; display: grid; place-items: center; background: #e9edf2; color: #16202c; font: 17px/1.5 system-ui, sans-serif; padding: 20px; }
          main { width: 100%; max-width: 400px; background: #fff; border-radius: 20px; padding: 28px; }
          .sim { background: #fff3cf; color: #5b4300; border-radius: 10px; padding: 10px 14px; font-size: 15px; }
          h1 { font-size: 18px; margin: 22px 0 2px; }
          .sum { font-size: 40px; font-weight: 650; font-variant-numeric: tabular-nums; margin: 6px 0 18px; overflow-wrap: anywhere; }
          button { width: 100%; min-height: 52px; border: 0; border-radius: 14px; font: inherit; font-weight: 600; margin-top: 10px; cursor: pointer; }
          .yes { background: #1a56c4; color: #fff; }
          .no { background: #e9edf2; color: #16202c; }
          button:focus-visible { outline: 3px solid #16202c; outline-offset: 2px; }
          p { margin: 0; }
        </style>
      </head>
      <body>
        <main>
          <p class="sim">${t.sim}</p>
          <h1>${t.to}: Stemwick</h1>
          <p>${String(p.meta.description ?? "")}</p>
          <p class="sum">${amountOf(p, lang)}</p>
          ${message ? html`<p role="status">${message}</p>` : ""}
          ${open
            ? html`<form method="post">
                <button class="yes" name="answer" value="pay">${t.pay}</button>
                ${p.provider === "payos" ? "" : html`<button class="no" name="answer" value="refuse">${t.refuse}</button>`}
              </form>`
            : p.status === "expired"
              ? html`<form method="post"><button class="no" name="answer" value="late">${t.late}</button></form>`
              : ""}
        </main>
      </body>
    </html>`;
}

export function bankPages(ctx: Context) {
  const app = new Hono();
  const langOf = (accept: string | undefined) => (/^\s*(ru|be|uk|kk)/i.test(accept ?? "") ? "ru" : "en");

  app.get("/:kind/:ref", async (c) => {
    const provider = providerOf[c.req.param("kind")];
    const p = provider && (await ctx.bank.get(provider, c.req.param("ref")));
    return p ? c.html(page(p, langOf(c.req.header("accept-language")))) : c.notFound();
  });

  app.post("/:kind/:ref", async (c) => {
    const provider = providerOf[c.req.param("kind")];
    if (!provider) return c.notFound();
    const payment = { provider, provider_ref: c.req.param("ref") };
    const { answer } = await c.req.parseBody();
    if (answer === "pay") await ctx.customer.payByQr(payment);
    if (answer === "late") await ctx.customer.payByQr(payment, true);
    if (answer === "refuse") await ctx.customer.refuseQr(payment);
    return c.redirect(c.req.path, 303);
  });
  return app;
}
