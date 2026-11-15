import type { BudgetReport, IncomeExpenseReport } from "@/api/types";
import { keptPercent, percentChange, sharePercent } from "./story";

export type Budget = BudgetReport["budgets"][number];
export type ExpenseRow = {
  id: string | null;
  name: string;
  spent: string;
  sub: { id: string; name: string; total: string }[];
  budget?: Budget;
  // Up this much on the period before, when that is worth saying.
  rise?: number;
};

// The report's sections, one per currency (never added up), in `order`:
// what was spent and came in, how spending compares with `before`, the share
// kept, and the categories largest first with their limits (a limited
// category with nothing spent still shows) and an unusual rise.
export function sections(input: {
  report: IncomeExpenseReport | null;
  before: IncomeExpenseReport | null;
  budgets: Budget[];
  exponentOf: (currency: string) => number;
  order: (currencies: string[]) => string[];
  noCategory: string;
}) {
  const { report, before, budgets, exponentOf, noCategory } = input;
  const currencies = new Set([
    ...(report?.currencies.map((c) => c.currency) ?? []),
    ...budgets.map((b) => b.currency),
  ]);
  return input.order([...currencies]).map((currency) => {
    const exponent = exponentOf(currency);
    const data = report?.currencies.find((c) => c.currency === currency);
    const was = before?.currencies.find((c) => c.currency === currency);
    const own = budgets.filter((b) => b.currency === currency);
    const spent = data?.expense.total ?? "0";
    const income = data?.income.total ?? "0";
    const expenses: ExpenseRow[] = (data?.expense.categories ?? []).map((c) => ({
      id: c.category_id ?? null,
      name: c.name ?? noCategory,
      spent: c.total,
      sub: c.subcategories.map((s) => ({ id: s.category_id, name: s.name, total: s.total })),
      budget: own.find((b) => b.category_id === c.category_id),
      rise: riseOf(
        c.total,
        spent,
        was?.expense.categories.find((x) => x.category_id === c.category_id)?.total,
        exponent,
      ),
    }));
    for (const b of own)
      if (!expenses.some((row) => row.id === b.category_id))
        expenses.push({ id: b.category_id, name: b.name, spent: "0", sub: [], budget: b });
    return {
      currency,
      exponent,
      spent,
      income,
      change: was ? percentChange(spent, was.expense.total, exponent) : null,
      kept: keptPercent(income, spent, exponent),
      // Ordering only: the amounts shown are the strings.
      expenses: expenses.toSorted((a, b) => Number(b.spent) - Number(a.spent)),
      incomes: data?.income.categories ?? [],
    };
  });
}

// A rise worth a note: at least 30% on before, in a category that is at least
// a twentieth of all spent (small ones swing a lot and mean little).
export function riseOf(now: string, all: string, was: string | undefined, exponent: number) {
  if (!was) return undefined;
  const rise = percentChange(now, was, exponent);
  const share = sharePercent(now, all, exponent);
  return rise !== null && rise >= 30 && share !== null && share >= 5 ? rise : undefined;
}
