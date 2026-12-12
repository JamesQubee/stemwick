// Eleven things that go wrong with payments in real life. Each scenario plays one of them against the
// same code that serves ordinary orders, one step per request, and ends with a count of the money.
import type { PlanRow } from "../billing/types.ts";
import { holdSeat, timetable } from "../classes.ts";
import type { Context } from "../context.ts";
import { ApiError } from "../errors.ts";
import { createOrder, quote, type Wanted } from "../orders.ts";
import { parseFacts } from "../payments/facts.ts";
import { drain, replay } from "../payments/inbox.ts";
import { refundPayment } from "../payments/refund.ts";
import type { Method, OrderRow, PaymentRow, Region } from "../payments/rows.ts";
import { logEvent } from "../payments/settle.ts";
import { patience, refresh, startPayment } from "../payments/start.ts";
import { findPlan, jumpToNextCharge, payOverdue, syncPlan, useCard } from "../plans.ts";
import { type Audit, audit } from "./audit.ts";
import { arm, disarm } from "./faults.ts";

type State = {
  orderIds: string[];
  orderId?: string;
  paymentId?: string;
  planId?: string;
  notes: Note[];
  memo: Record<string, string | number>;
  tries: number;
};
export type Note = { code: string; detail?: Record<string, unknown> };
export type Check = { code: string; ok: boolean };

type RunRow = {
  id: string;
  user_id: string;
  scenario: string;
  step: number;
  due_at: Date;
  state: State;
  checks: { list: Check[]; audit: Audit[] } | null;
  passed: boolean | null;
  started_at: Date;
  finished_at: Date | null;
};

class Run {
  readonly ctx: Context;
  readonly row: RunRow;
  checks: Check[];
  constructor(ctx: Context, row: RunRow) {
    this.ctx = ctx;
    this.row = row;
    this.checks = row.checks?.list ?? [];
  }
  get user() {
    return this.row.user_id;
  }
  get s() {
    return this.row.state;
  }
  note(code: string, detail?: Record<string, unknown>) {
    this.s.notes.push({ code, ...(detail ? { detail } : {}) });
  }
  check(code: string, ok: boolean) {
    this.checks.push({ code, ok });
  }

  async order(wanted: Wanted): Promise<OrderRow> {
    const { amount } = await quote(this.ctx, this.user, wanted);
    const order = await createOrder(this.ctx, this.user, { ...wanted, expected: amount } as never);
    this.s.orderIds.push(order.id);
    this.s.orderId = order.id;
    return order;
  }
  bouquet = (region: Region = "EU") =>
    this.order({
      kind: "shop",
      region,
      stems: [
        { item: "stem:peony", qty: 3 },
        { item: "stem:anemone", qty: 2 },
        { item: "stem:lavender", qty: 3 },
        { item: "stem:eucalyptus", qty: 2 },
      ],
      wrap: "kraft",
      ribbon: "raspberry",
      note: "",
      slot: `${new Date(Date.now() + 86_400_000).toISOString().slice(0, 10)}T12`,
    });

  async start(method: Method, key: string = crypto.randomUUID()): Promise<PaymentRow> {
    const p = await startPayment(this.ctx, this.user, this.s.orderId!, method, key);
    this.s.paymentId = p.id;
    return p;
  }
  async payment(): Promise<PaymentRow> {
    const [p] = await this.ctx.sql<PaymentRow[]>`select * from payments where id = ${this.s.paymentId!}`;
    return p!;
  }
  /** Waits for the payment to reach [done]; after a few tries asks the provider directly. */
  async reaches(done: (p: PaymentRow) => boolean): Promise<boolean> {
    await drain(this.ctx, this.user);
    let p = await this.payment();
    if (!done(p) && this.s.tries >= 2) p = await refresh(this.ctx, this.user, p.id, 0);
    return done(p);
  }
  async paymentsOf(orderId: string): Promise<PaymentRow[]> {
    return this.ctx.sql<PaymentRow[]>`select * from payments where order_id = ${orderId}`;
  }
  plan = (): Promise<PlanRow> => findPlan(this.ctx, this.user, this.s.planId!);
}

/** Returning false means "not yet": the step is tried again on the next request. */
type Step = { code: string; pause?: number; run(r: Run): Promise<boolean | void> };

const order: Step = { code: "order", run: async (r) => void (await r.bouquet()) };
const start: Step = { code: "start", run: async (r) => void (await r.start("card")) };
const pay: Step = { code: "pay", run: async (r) => r.ctx.customer.payByCard(await r.payment(), "good") };
const confirmed: Step = { code: "confirmed", run: (r) => r.reaches((p) => p.state === "paid") };

const subscribe: Step[] = [
  {
    code: "subscribe",
    run: async (r) => {
      const o = await r.order({ kind: "plan", region: "EU", size: "m", everyWeeks: 1 });
      const [plan] = await r.ctx.sql<PlanRow[]>`select * from subscriptions where order_id = ${o.id}`;
      r.s.planId = plan!.id;
      const p = await r.start("card");
      await r.ctx.customer.payByCard(p, "good");
    },
  },
  {
    code: "subscribed",
    run: async (r) => {
      if (!(await r.reaches((p) => p.state === "paid"))) return false;
      return (await syncPlan(r.ctx, await r.plan())).status === "active";
    },
  },
];

export const scenarios: Record<string, Step[]> = {
  lost_answer: [
    order,
    {
      code: "answer_lost",
      run: async (r) => {
        const key = crypto.randomUUID();
        const p = await r.start("card", key);
        r.s.memo = { key, first: p.id };
        await logEvent(r.ctx.sql, { userId: r.user, orderId: p.order_id, paymentId: p.id }, { source: "lab", type: "answer.lost" });
      },
    },
    {
      code: "retry_same_key",
      run: async (r) => {
        const p = await r.start("card", String(r.s.memo.key));
        r.check("same_payment", p.id === r.s.memo.first);
      },
    },
    pay,
    confirmed,
    { code: "count", run: async (r) => r.check("one_payment", (await r.paymentsOf(r.s.orderId!)).length === 1) },
  ],

  three_d_secure: [
    order,
    start,
    { code: "bank_asks", run: async (r) => r.ctx.customer.payByCard(await r.payment(), "challenge") },
    { code: "window_closed", pause: 1200, run: (r) => r.reaches((p) => p.state === "requires_action") },
    {
      code: "still_open",
      run: async (r) => {
        const [o] = await r.ctx.sql<OrderRow[]>`select * from orders where id = ${r.s.orderId!}`;
        r.check("order_kept", o!.status === "open");
      },
    },
    {
      code: "pay_again",
      run: async (r) => {
        const before = await r.payment();
        const p = await r.start("card");
        r.check("first_closed", p.id === before.id || (await r.paymentsOf(p.order_id)).some((x) => x.id === before.id && x.state === "canceled"));
        await r.ctx.customer.payByCard(p, "good");
      },
    },
    confirmed,
  ],

  declined_then_paid: [
    order,
    start,
    { code: "declined", run: async (r) => r.ctx.customer.payByCard(await r.payment(), "declined") },
    { code: "bouquet_kept", pause: 1500, run: (r) => r.reaches((p) => p.state === "failed") },
    { code: "another_card", run: async (r) => r.ctx.customer.payByCard(await r.payment(), "good") },
    confirmed,
    { code: "count", run: async (r) => r.check("one_payment", (await r.paymentsOf(r.s.orderId!)).length === 1) },
  ],

  app_killed: [
    order,
    start,
    {
      code: "killed",
      pause: 1500,
      run: async (r) => {
        // Nobody is listening: the webhook is lost too, so only the question on the next start helps.
        await arm(r.ctx, r.user, "lose_webhook", 0, 5);
        const p = await r.payment();
        await logEvent(r.ctx.sql, { userId: r.user, orderId: p.order_id, paymentId: p.id }, { source: "lab", type: "app.killed" });
        await r.ctx.customer.payByCard(p, "good");
      },
    },
    { code: "not_known", pause: 1200, run: async (r) => r.check("shop_unaware", (await r.payment()).state !== "paid") },
    {
      code: "reopened",
      run: async (r) => {
        const p = await refresh(r.ctx, r.user, r.s.paymentId!, 0);
        if (p.state !== "paid") return false;
        await disarm(r.ctx, r.user);
        r.check("recovered", true);
      },
    },
  ],

  late_webhook: [
    order,
    { code: "slow_webhooks", run: (r) => arm(r.ctx, r.user, "delay_webhook", 9_000, 4) },
    start,
    { ...pay, pause: patience },
    {
      code: "asked_provider",
      run: async (r) => {
        const p = await refresh(r.ctx, r.user, r.s.paymentId!, 0);
        if (p.state !== "paid") return false;
        r.check("known_before_webhook", true);
      },
    },
    {
      code: "webhook_arrives",
      run: async (r) => {
        await drain(r.ctx, r.user);
        const [waiting] = await r.ctx.sql`select 1 from webhook_inbox where user_id = ${r.user} and processed_at is null limit 1`;
        if (waiting) return false;
        await disarm(r.ctx, r.user);
        r.check("nothing_changed", (await r.payment()).state === "paid");
      },
    },
  ],

  webhook_storm: [
    order,
    { code: "repeating_webhooks", run: (r) => arm(r.ctx, r.user, "repeat_webhook", 4, 6) },
    start,
    pay,
    confirmed,
    {
      code: "refund_part",
      run: async (r) => {
        await refundPayment(r.ctx, r.user, r.s.paymentId!, { amount: 650, reason: "lab", requestKey: crypto.randomUUID() });
      },
    },
    {
      code: "replayed_backwards",
      pause: 900,
      run: async (r) => {
        const before = JSON.stringify((await r.payment()).facts);
        const count = await replay(r.ctx, r.s.paymentId!);
        await disarm(r.ctx, r.user);
        r.note("replayed", { count });
        r.check("same_facts", JSON.stringify((await r.payment()).facts) === before);
      },
    },
  ],

  price_changed: [
    {
      code: "tampered",
      run: async (r) => {
        const wanted = { kind: "shop", region: "EU", stems: [{ item: "stem:peony", qty: 9 }], wrap: "kraft", ribbon: "raspberry", note: "", slot: "2027-01-01T12" } as const;
        const refused = await createOrder(r.ctx, r.user, { ...wanted, stems: [...wanted.stems], expected: 100 } as never).then(
          () => null,
          (e: unknown) => (e instanceof ApiError ? e : Promise.reject(e)),
        );
        r.note("sent_price", { sent: 100, real: refused?.detail.amount, currency: "EUR" });
        r.check("refused", refused?.code === "price_changed");
      },
    },
    { code: "right_price", run: async (r) => void (await r.bouquet()) },
    start,
    pay,
    confirmed,
    {
      code: "full_price",
      run: async (r) => {
        const p = await r.payment();
        r.check("full_price", parseFacts(p.facts).captured === p.amount);
      },
    },
  ],

  last_seat: [
    {
      code: "one_seat_left",
      run: async (r) => {
        const sessions = await timetable(r.ctx, r.user);
        const session = sessions.find((s) => s.seats.filter((x) => x.state === "free").length >= 1);
        if (!session) throw new ApiError(409, "no_seats");
        const [last, ...rest] = session.seats.filter((x) => x.state === "free");
        if (rest.length) {
          await r.ctx.sql`
            update seats set holder = 'guest:Lab' where session_id = ${session.id} and seat in ${r.ctx.sql(rest.map((x) => x.seat))}`;
        }
        r.s.memo = { sessionId: session.id, seat: last!.seat };
      },
    },
    {
      code: "both_press",
      pause: 1000,
      run: async (r) => {
        const { sessionId, seat } = r.s.memo as { sessionId: string; seat: number };
        // Twenty presses at the same moment, from two people.
        const presses = Array.from({ length: 20 }, (_, i) => (i % 2 ? r.user : "guest:Rival"));
        const results = await Promise.allSettled(presses.map((who) => holdSeat(r.ctx, r.user, sessionId, seat, who)));
        const winners = new Set(presses.filter((_, i) => results[i]!.status === "fulfilled"));
        const mine = winners.has(r.user);
        r.s.memo.mine = mine ? 1 : 0;
        r.note(mine ? "you_won" : "rival_won");
        r.check("one_winner", winners.size === 1);
      },
    },
    {
      code: "winner_pays",
      run: async (r) => {
        const { sessionId, seat, mine } = r.s.memo as { sessionId: string; seat: number; mine: number };
        if (!mine) {
          // The other guest lets the seat go, so that the rest of the story can be shown.
          await r.ctx.sql`update seats set holder = null, hold_until = null where session_id = ${sessionId} and seat = ${seat}`;
          await holdSeat(r.ctx, r.user, sessionId, seat);
        }
        await r.order({ kind: "class", region: "EU", sessionId, seat });
        await r.ctx.customer.payByCard(await r.start("card"), "good");
      },
    },
    { code: "deposit_held", run: (r) => r.reaches((p) => p.state === "authorized") },
    {
      code: "seats_put_back",
      run: async (r) => {
        const { sessionId } = r.s.memo as { sessionId: string };
        await r.ctx.sql`update seats set holder = null where session_id = ${sessionId} and holder = 'guest:Lab'`;
        const [n] = await r.ctx.sql<{ n: number }[]>`select count(*)::int as n from seats where session_id = ${sessionId} and order_id = ${r.s.orderId!}`;
        r.check("one_seat_booked", n!.n === 1);
      },
    },
  ],

  failed_renewal: [
    ...subscribe,
    { code: "card_breaks", run: async (r) => void (await useCard(r.ctx, await r.plan(), "declining")) },
    { code: "week_passes", run: async (r) => void (await jumpToNextCharge(r.ctx, await r.plan())) },
    {
      code: "renewal_failed",
      pause: 1200,
      run: async (r) => {
        await drain(r.ctx, r.user);
        const plan = await syncPlan(r.ctx, await r.plan());
        if (plan.status !== "past_due" || (await r.ctx.billing.clockBusy(plan))) return false;
        r.check("plan_kept", true);
      },
    },
    { code: "new_card", run: async (r) => void (await useCard(r.ctx, await r.plan(), "good")) },
    { code: "bill_paid", run: async (r) => void (await payOverdue(r.ctx, await r.plan())) },
    {
      code: "plan_back",
      run: async (r) => {
        await drain(r.ctx, r.user);
        const [bill] = await r.ctx.sql`
          select 1 from ledger_entries e join subscriptions s on s.order_id = e.order_id where s.id = ${r.s.planId!} and e.kind = 'invoice'`;
        return Boolean(bill) && (await syncPlan(r.ctx, await r.plan())).status === "active";
      },
    },
  ],

  paid_after_expiry: [
    { code: "order", run: async (r) => void (await r.bouquet("VN")) },
    { code: "qr_shown", run: async (r) => void (await r.start("vietqr")) },
    {
      code: "qr_expired",
      pause: 1200,
      run: async (r) => {
        await r.ctx.customer.letQrExpire(await r.payment());
        const p = await refresh(r.ctx, r.user, r.s.paymentId!, 0);
        r.check("expired", p.state === "expired");
      },
    },
    { code: "paid_anyway", run: async (r) => void (await r.ctx.customer.payByQr(await r.payment(), true)) },
    {
      code: "money_back",
      run: async (r) => {
        if (!(await r.reaches((p) => p.state === "refunded"))) return false;
        const p = await r.payment();
        const [o] = await r.ctx.sql<OrderRow[]>`select * from orders where id = ${p.order_id}`;
        r.check("returned_in_full", p.surplus && parseFacts(p.facts).refunded === p.amount);
        r.check("order_not_confirmed", o!.status === "open");
      },
    },
  ],

  partial_refund: [
    order,
    start,
    pay,
    confirmed,
    {
      code: "one_stem_broken",
      run: async (r) => {
        const key = crypto.randomUUID();
        const back = { amount: 650, reason: "lab", requestKey: key };
        // Two quick taps on "refund" must return the money once.
        await Promise.all([1, 2].map(() => refundPayment(r.ctx, r.user, r.s.paymentId!, back)));
      },
    },
    {
      code: "part_returned",
      run: async (r) => {
        if (!(await r.reaches((p) => p.state === "partially_refunded"))) return false;
        r.check("returned_once", parseFacts((await r.payment()).facts).refunded === 650);
      },
    },
  ],
};

const maxTries = 45;

export async function startRun(ctx: Context, userId: string, scenario: string) {
  if (!scenarios[scenario]) throw new ApiError(404, "no_such_scenario");
  await disarm(ctx, userId);
  // One run at a time: an unfinished one is given up.
  await ctx.sql`update lab_runs set finished_at = now(), passed = false where user_id = ${userId} and finished_at is null`;
  const state: State = { orderIds: [], notes: [], memo: {}, tries: 0 };
  const [row] = await ctx.sql<RunRow[]>`
    insert into lab_runs (user_id, scenario, state) values (${userId}, ${scenario}, ${ctx.sql.json(state as never)}) returning *`;
  return runView(row!);
}

/** Plays the next step if its time has come. The app calls this about once a second. */
export async function stepRun(ctx: Context, userId: string, runId: string) {
  // Taking the step also postpones it, so two requests at once cannot play it twice.
  const [row] = await ctx.sql<RunRow[]>`
    update lab_runs set due_at = now() + interval '25 seconds'
    where id = ${runId} and user_id = ${userId} and finished_at is null and due_at <= now() returning *`;
  if (!row) {
    const [current] = await ctx.sql<RunRow[]>`select * from lab_runs where id = ${runId} and user_id = ${userId}`;
    if (!current) throw new ApiError(404, "run_not_found");
    return runView(current);
  }
  const steps = scenarios[row.scenario]!;
  const step = steps[row.step]!;
  const run = new Run(ctx, row);
  let over = false;
  let next = row.step;
  let pause = 0;
  try {
    if ((await step.run(run)) === false) {
      run.s.tries++;
      pause = 400;
      if (run.s.tries >= maxTries) {
        run.check("finished", false);
        over = true;
      }
    } else {
      run.s.notes.push({ code: step.code });
      run.s.tries = 0;
      next++;
      pause = step.pause ?? 0;
      over = next === steps.length;
    }
  } catch (error) {
    console.error(`lab ${row.scenario}/${step.code}:`, error);
    run.note("error", { message: (error as Error).message });
    run.check("finished", false);
    over = true;
  }
  let books: Audit[] = [];
  if (over) {
    await disarm(ctx, userId);
    books = await audit(ctx, userId, run.s.orderIds);
    run.check("books_agree", books.length > 0 && books.every((b) => b.ok));
  }
  const [after] = await ctx.sql<RunRow[]>`
    update lab_runs set step = ${next}, state = ${ctx.sql.json(run.s as never)}, due_at = now() + ${`${pause} milliseconds`}::interval,
      checks = ${ctx.sql.json({ list: run.checks, audit: books } as never)},
      passed = ${over ? run.checks.every((c) => c.ok) : null}, finished_at = ${over ? new Date() : null}
    where id = ${runId} returning *`;
  return runView(after!);
}

function runView(r: RunRow) {
  return {
    id: r.id,
    scenario: r.scenario,
    step: r.step,
    steps: scenarios[r.scenario]!.map((s) => s.code),
    orderId: r.state.orderId ?? null,
    planId: r.state.planId ?? null,
    notes: r.state.notes,
    checks: r.checks?.list ?? [],
    audit: r.checks?.audit ?? [],
    passed: r.passed,
    startedAt: r.started_at,
    finishedAt: r.finished_at,
  };
}

/** The last result of each scenario, for the scoreboard. */
export async function lastRuns(ctx: Context, userId: string) {
  const rows = await ctx.sql<RunRow[]>`
    select distinct on (scenario) * from lab_runs where user_id = ${userId} and finished_at is not null order by scenario, started_at desc`;
  return rows.map(runView);
}
