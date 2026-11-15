import { describe, expect, test } from "bun:test";
import {
  aheadOfMonth,
  comparison,
  keptPercent,
  monthElapsed,
  percentChange,
  sharePercent,
} from "./story";

describe("comparison", () => {
  test("the current month against the same days of the one before", () => {
    expect(comparison({ from: "2026-11-01", to: "2026-11-30" }, "2026-11-15")).toEqual({
      kind: "days",
      current: { from: "2026-11-01", to: "2026-11-15" },
      previous: { from: "2026-10-01", to: "2026-10-15" },
      elapsed: 50,
    });
  });

  test("days past the end of a shorter month stop at its end", () => {
    expect(comparison({ from: "2026-03-01", to: "2026-03-31" }, "2026-03-30")?.previous).toEqual({
      from: "2026-02-01",
      to: "2026-02-28",
    });
  });

  test("a past month against the whole month before; other periods against nothing", () => {
    expect(comparison({ from: "2026-10-01", to: "2026-10-31" }, "2026-11-15")).toEqual({
      kind: "month",
      current: { from: "2026-10-01", to: "2026-10-31" },
      previous: { from: "2026-09-01", to: "2026-09-30" },
    });
    expect(comparison({ from: "2026-10-05", to: "2026-10-20" }, "2026-11-15")).toBeNull();
    expect(comparison({ from: "2026-12-01", to: "2026-12-31" }, "2026-11-15")).toBeNull();
  });
});

describe("percents", () => {
  test("change rounds towards zero and needs something before", () => {
    expect(percentChange("88.00", "100.00", 2)).toBe(-12);
    expect(percentChange("140.50", "100.00", 2)).toBe(40);
    expect(percentChange("5.00", "0.00", 2)).toBeNull();
  });

  test("share of a whole", () => {
    expect(sharePercent("30.00", "200.00", 2)).toBe(15);
    expect(sharePercent("30.00", "0.00", 2)).toBeNull();
  });

  test("kept is the share of income not spent", () => {
    expect(keptPercent("15000000", "6255000", 0)).toBe(58);
    expect(keptPercent("100", "120", 0)).toBeNull();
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
