import { monthRange } from "@/lib/dates";
import { toDecimal, toMinor } from "@/lib/money";

export type Month = { month: string; total: string; limit: string | null };

// The average a month over the full months (all but the last, the current
// one), from the first that had anything; null without one.
export function monthlyAverage(months: Month[], exponent: number) {
  const full = months.slice(0, -1);
  const first = full.findIndex((m) => toMinor(m.total, exponent) !== 0n);
  if (first < 0) return null;
  const counted = full.slice(first);
  const sum = counted.reduce((total, m) => total + toMinor(m.total, exponent), 0n);
  return { amount: toDecimal(sum / BigInt(counted.length), exponent), months: counted.length };
}

// Of the full months that had a limit, in how many spending stayed within it.
export function keptWithin(months: Month[], exponent: number) {
  const limited = months.slice(0, -1).filter((m) => m.limit !== null);
  const kept = limited.filter(
    (m) => toMinor(m.total, exponent) <= toMinor(m.limit ?? "0", exponent),
  ).length;
  return limited.length ? { kept, of: limited.length } : null;
}

// How far through its month a day is, in whole percents.
export function monthElapsed(day: string): number {
  const last = Number(monthRange(day.slice(0, 7)).to.slice(8, 10));
  return Math.floor((Number(day.slice(8, 10)) * 100) / last);
}

// Spending ahead of the month: more of a limit gone than of the month, by more
// than ten points, and not over the limit yet (that is said on its own).
export const aheadOfMonth = (spentPercent: number, elapsed: number) =>
  spentPercent <= 100 && spentPercent > elapsed + 10;
