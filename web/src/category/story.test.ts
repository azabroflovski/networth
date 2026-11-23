import { describe, expect, test } from "bun:test";
import { aheadOfMonth, keptWithin, monthElapsed, monthlyAverage } from "./story";

const m = (month: string, total: string, limit: string | null = null) => ({ month, total, limit });

describe("monthlyAverage", () => {
  test("over the full months from the first with spending, the current one left out", () => {
    const months = [
      m("2026-07", "0.00"),
      m("2026-08", "100.00"),
      m("2026-09", "201.00"),
      m("2026-10", "0"),
    ];
    expect(monthlyAverage([...months, m("2026-11", "999.00")], 2)).toEqual({
      amount: "100.33",
      months: 3,
    });
    expect(monthlyAverage([m("2026-11", "50.00")], 2)).toBeNull();
  });
});

describe("keptWithin", () => {
  test("counts full months with a limit, within it or not", () => {
    const months = [
      m("2026-08", "100", null),
      m("2026-09", "100", "150"),
      m("2026-10", "200", "150"),
      m("2026-11", "10", "150"),
    ];
    expect(keptWithin(months, 0)).toEqual({ kept: 1, of: 2 });
    expect(keptWithin([m("2026-11", "10", "150")], 0)).toBeNull();
  });
});

describe("the month's pace", () => {
  test("how far through the month a day is", () => {
    expect(monthElapsed("2026-11-15")).toBe(50);
    expect(monthElapsed("2026-02-28")).toBe(100);
  });

  test("ahead means more of the limit gone than of the month, by over ten points", () => {
    expect(aheadOfMonth(84, 50)).toBe(true);
    expect(aheadOfMonth(60, 50)).toBe(false);
    expect(aheadOfMonth(120, 50)).toBe(false);
  });
});
