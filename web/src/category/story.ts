import { toDecimal, toMinor } from "@/money";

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
