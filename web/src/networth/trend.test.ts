import { describe, expect, test } from "bun:test";
import type { NetWorthReport } from "@/api/types";
import { change, cushion, monthlyAverage, series } from "./trend";

const point = (on: string, net: string, assets = net): NetWorthReport => ({
  on,
  currencies: [{ currency: "UZS", assets, liabilities: "0.00", net }],
});

describe("series", () => {
  test("starts at the first month with money, and takes one currency", () => {
    const points = [
      point("2026-08-31", "0.00"),
      point("2026-09-30", "100.00"),
      { on: "2026-10-31", currencies: [] },
    ];
    expect(series(points, "UZS")).toEqual([
      { on: "2026-09-30", value: "100.00" },
      { on: "2026-10-31", value: "0" },
    ]);
    expect(series(points, "USD")).toEqual([]);
  });

  test("a month where assets and debts cancel out still counts", () => {
    const points = [point("2026-09-30", "0.00", "50.00"), point("2026-10-31", "10.00")];
    expect(series(points, "UZS")).toHaveLength(2);
  });
});

describe("change and average", () => {
  const points = [
    { on: "2026-08-31", value: "100.00" },
    { on: "2026-09-30", value: "250.50" },
    { on: "2026-10-15", value: "200.00" },
  ];

  test("change is against the month before", () => {
    expect(change(points, 2)).toBe("-50.50");
    expect(change(points.slice(0, 1), 2)).toBeNull();
  });

  test("the average needs two months and rounds towards zero", () => {
    expect(monthlyAverage(points, 2)).toEqual({ amount: "50.00", months: 2 });
    expect(monthlyAverage(points.slice(0, 2), 2)).toBeNull();
    expect(monthlyAverage([points[0]!, points[0]!, { on: "x", value: "100.01" }], 2)).toEqual({
      amount: "0.00",
      months: 2,
    });
  });
});

describe("cushion", () => {
  test("months of spending covered, in tenths", () => {
    expect(cushion("900.00", "600.00", 3, 2)).toBe(4.5);
    expect(cushion("0.00", "600.00", 3, 2)).toBeNull();
    expect(cushion("900.00", "0.00", 3, 2)).toBeNull();
  });
});
