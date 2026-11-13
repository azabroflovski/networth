import { describe, expect, test } from "bun:test";
import type { Recurring } from "@/api/types";
import { costs, parseSchedule, yearly } from "./schedule";

const item = (attrs: Partial<Recurring>): Recurring =>
  ({
    type: "expense",
    currency: "UZS",
    amount: "120000.00",
    unit: "month",
    every: 1,
    paused_at: null,
    ...attrs,
  }) as Recurring;

describe("schedule", () => {
  test("parses a schedule value", () => {
    expect(parseSchedule("month:3")).toEqual({ unit: "month", every: 3 });
  });

  test("a year of payments", () => {
    expect(yearly("120000.00", "month", 1, 2)).toBe("1440000.00");
    expect(yearly("300.00", "month", 3, 2)).toBe("1200.00");
    expect(yearly("10.00", "week", 2, 2)).toBe("260.00");
    expect(yearly("99.99", "year", 1, 2)).toBe("99.99");
  });

  test("costs count active expense templates with an amount, per currency", () => {
    const result = costs(
      [
        item({}),
        item({ currency: "USD", amount: "9.99" }),
        item({ amount: null }),
        item({ paused_at: "2026-01-01T00:00:00Z" }),
        item({ type: "income" }),
        item({ unit: "year", amount: "1200000.00" }),
      ],
      () => 2,
    );
    expect(result).toEqual([
      { currency: "UZS", month: "220000.00", year: "2640000.00" },
      { currency: "USD", month: "9.99", year: "119.88" },
    ]);
    expect(costs([item({ type: "income" }), item({})], () => 2, "income")).toEqual([
      { currency: "UZS", month: "120000.00", year: "1440000.00" },
    ]);
  });
});
