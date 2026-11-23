import type { DuePayment } from "@/lib/api/types";
import { shiftDays } from "@/lib/dates";
import { sumDecimals } from "@/lib/money";

// How far ahead "soon" looks: a week, the payments one can still plan for.
export const SOON_DAYS = 7;

// What is due after `today` within the next week, soonest first; a payment
// repeating weekly may come more than once.
export function upcoming(due: DuePayment[], today: string): DuePayment[] {
  const until = shiftDays(today, SOON_DAYS);
  return due
    .filter((d) => d.due_on > today && d.due_on <= until)
    .toSorted((a, b) => a.due_on.localeCompare(b.due_on));
}

// Money going out soon (expenses): a total per currency, payments without
// an amount left out of it but named.
export function soonSpent(due: DuePayment[], today: string) {
  const items = upcoming(due, today).filter((d) => d.recurring.type === "expense");
  const totals = new Map<string, string[]>();
  for (const d of items) {
    if (!d.recurring.amount) continue;
    const { currency, amount } = d.recurring;
    totals.set(currency, [...(totals.get(currency) ?? []), amount]);
  }
  return {
    items,
    totals: [...totals].map(([currency, amounts]) => ({ currency, amount: sumDecimals(amounts) })),
  };
}
