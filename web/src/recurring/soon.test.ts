import { expect, test } from "bun:test";
import type { DuePayment, Recurring } from "@/lib/api/types";
import { shiftDays } from "@/lib/dates";
import { soonSpent, upcoming } from "./soon";

const TODAY = "2026-11-23";
const due = (days: number, type: Recurring["type"], amount: string | null, currency = "UZS") =>
  ({
    recurring: { id: `${type}-${days}`, type, amount, currency } as Recurring,
    due_on: shiftDays(TODAY, days),
  }) as DuePayment;

test("soon is the coming week after today, soonest first", () => {
  const list = [
    due(8, "expense", "5"),
    due(3, "expense", "10"),
    due(0, "expense", "1"),
    due(1, "income", "100"),
  ];
  expect(upcoming(list, TODAY).map((d) => d.recurring.id)).toEqual(["income-1", "expense-3"]);
});

test("what goes out soon is the expenses, summed per currency, the unknown named only", () => {
  const list = [
    due(1, "expense", "10.50"),
    due(2, "expense", "4.50"),
    due(3, "expense", null),
    due(4, "expense", "2", "USD"),
    due(5, "income", "100"),
    due(6, "transfer", "50"),
  ];
  const { items, totals } = soonSpent(list, TODAY);
  expect(items).toHaveLength(4);
  expect(totals).toEqual([
    { currency: "UZS", amount: "15.00" },
    { currency: "USD", amount: "2" },
  ]);
});
