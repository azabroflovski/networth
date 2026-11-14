import type { NetWorthReport } from "@/api/types";
import { toDecimal, toMinor } from "@/money";

export type Point = { on: string; value: string };

// One currency's net worth by month, from the first month it had any money:
// the empty months before say nothing about a trend.
export function series(points: NetWorthReport[], currency: string): Point[] {
  const rows = points.map((p) => ({
    on: p.on,
    c: p.currencies.find((x) => x.currency === currency),
  }));
  const first = rows.findIndex(
    ({ c }) => c && [c.assets, c.liabilities].some((v) => /[1-9]/.test(v)),
  );
  return first < 0 ? [] : rows.slice(first).map(({ on, c }) => ({ on, value: c?.net ?? "0" }));
}

// What changed since the end of the month before the last point.
export function change(points: Point[], exponent: number): string | null {
  const [before, last] = points.slice(-2);
  if (!before || !last) return null;
  return toDecimal(toMinor(last.value, exponent) - toMinor(before.value, exponent), exponent);
}

// The average change a month over the whole series, once it spans two
// months at least; rounded towards zero to the minor unit.
export function monthlyAverage(points: Point[], exponent: number) {
  const months = points.length - 1;
  const first = points[0];
  const last = points.at(-1);
  if (months < 2 || !first || !last) return null;
  const total = toMinor(last.value, exponent) - toMinor(first.value, exponent);
  return { amount: toDecimal(total / BigInt(months), exponent), months };
}

// How many months what is mine would cover at the average spending of the
// last `months` months, in tenths; null when there is nothing to cover with
// or nothing spent.
export function cushion(mine: string, spent: string, months: number, exponent: number) {
  const have = toMinor(mine, exponent);
  const out = toMinor(spent, exponent);
  if (have <= 0n || out <= 0n || months < 1) return null;
  return Number((have * BigInt(months) * 10n) / out) / 10;
}
