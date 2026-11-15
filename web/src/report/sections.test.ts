import { describe, expect, test } from "bun:test";
import type { IncomeExpenseReport } from "@/api/types";
import { type Budget, riseOf, sections } from "./sections";

const breakdown = (total: string, categories: [string | null, string][]) => ({
  total,
  categories: categories.map(([id, sum]) => ({
    category_id: id,
    name: id,
    total: sum,
    subcategories: [],
  })),
});
const period = (expense: [string | null, string][], income = "0.00"): IncomeExpenseReport =>
  ({
    from: "2026-11-01",
    to: "2026-11-15",
    currencies: [
      {
        currency: "UZS",
        expense: breakdown(
          expense.reduce((t, [, v]) => (Number(t) + Number(v)).toFixed(2), "0.00"),
          expense,
        ),
        income: breakdown(income, []),
        net: "0.00",
      },
    ],
  }) as IncomeExpenseReport;

const build = (
  report: IncomeExpenseReport,
  before: IncomeExpenseReport | null,
  budgets: Budget[] = [],
) =>
  sections({
    report,
    before,
    budgets,
    exponentOf: () => 2,
    order: (c) => c,
    noCategory: "Без категории",
  });

describe("sections", () => {
  test("categories largest first, an unusual rise noted, no category named", () => {
    const now = period(
      [
        ["food", "300.00"],
        [null, "50.00"],
        ["fun", "650.00"],
      ],
      "2000.00",
    );
    const was = period([
      ["food", "200.00"],
      ["fun", "640.00"],
    ]);
    const [uzs] = build(now, was);
    expect(uzs!.expenses.map((r) => r.name)).toEqual(["fun", "food", "Без категории"]);
    expect(uzs!.expenses.find((r) => r.id === "food")!.rise).toBe(50);
    expect(uzs!.expenses.find((r) => r.id === "fun")!.rise).toBeUndefined();
    expect(uzs!.change).toBe(19);
    expect(uzs!.kept).toBe(50);
  });

  test("a limited category with nothing spent still shows", () => {
    const budget = {
      category_id: "gift",
      name: "gift",
      currency: "UZS",
      limit: "100.00",
    } as Budget;
    const [uzs] = build(period([["food", "10.00"]]), null, [budget]);
    expect(uzs!.expenses.map((r) => [r.id, r.spent])).toEqual([
      ["food", "10.00"],
      ["gift", "0"],
    ]);
    expect(uzs!.change).toBeNull();
  });
});

describe("riseOf", () => {
  test("30% at least, in a category of 5% of spending at least", () => {
    expect(riseOf("130.00", "1000.00", "100.00", 2)).toBe(30);
    expect(riseOf("40.00", "1000.00", "10.00", 2)).toBeUndefined();
    expect(riseOf("120.00", "1000.00", "100.00", 2)).toBeUndefined();
  });
});
