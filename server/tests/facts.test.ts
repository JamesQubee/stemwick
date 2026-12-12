import fc from "fast-check";
import { describe, expect, test } from "vitest";
import { type Facts, holdsMoney, isSettled, merge, noFacts, stateOf } from "../src/payments/facts.ts";

const amount = fc.constantFrom(0, 0, 500, 2000);
const facts: fc.Arbitrary<Facts> = fc.record({
  authorized: amount,
  captured: amount,
  refunded: amount,
  closed: fc.constantFrom(null, null, "canceled" as const, "expired" as const),
  attempt: fc.record({
    at: fc.integer({ min: 0, max: 5 }),
    status: fc.constantFrom("created" as const, "requires_action" as const, "processing" as const, "failed" as const),
    code: fc.constantFrom("declined", "expired_card", "insufficient_funds"),
  }),
});

describe("what is known about a payment", () => {
  test("any order and any number of repeats give the same result", () => {
    fc.assert(
      fc.property(fc.array(facts, { minLength: 1, maxLength: 8 }), fc.infiniteStream(fc.nat()), (events, random) => {
        const once = events.reduce(merge, noFacts);
        const shuffled = [...events, ...events].map((e) => [random.next().value as number, e] as const).sort((a, b) => a[0] - b[0]);
        expect(shuffled.reduce((sum, [, e]) => merge(sum, e), noFacts)).toEqual(once);
      }),
      { numRuns: 2000 },
    );
  });

  test("messages can be merged in groups", () => {
    fc.assert(
      fc.property(facts, facts, facts, (a, b, c) => {
        expect(merge(merge(a, b), c)).toEqual(merge(a, merge(b, c)));
      }),
      { numRuns: 2000 },
    );
  });

  test("a paid payment never becomes unpaid", () => {
    fc.assert(
      fc.property(facts, fc.array(facts, { maxLength: 8 }), (first, later) => {
        let known = merge(noFacts, first);
        let paid = holdsMoney(stateOf(known));
        for (const f of later) {
          known = merge(known, f);
          if (paid) expect(holdsMoney(stateOf(known))).toBe(true);
          paid = holdsMoney(stateOf(known));
        }
      }),
      { numRuns: 2000 },
    );
  });

  test("a settled payment only moves on when money moves", () => {
    fc.assert(
      fc.property(facts, facts, (a, b) => {
        const before = merge(noFacts, a);
        const after = merge(before, b);
        if (!isSettled(stateOf(before)) || stateOf(after) === stateOf(before)) return;
        const moneyMoved = after.captured > before.captured || after.refunded > before.refunded || after.authorized > before.authorized;
        expect(moneyMoved || after.closed !== before.closed).toBe(true);
      }),
      { numRuns: 2000 },
    );
  });

  test("a new attempt replaces a declined one", () => {
    const declined = merge(noFacts, { ...noFacts, attempt: { at: 10, status: "failed", code: "declined" } });
    expect(stateOf(declined)).toBe("failed");
    expect(stateOf(merge(declined, { ...noFacts, attempt: { at: 20, status: "processing" } }))).toBe("processing");
    expect(stateOf(merge(declined, { ...noFacts, captured: 500 }))).toBe("paid");
  });
});
