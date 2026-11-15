import { monthRange, shiftMonth } from "@/dates";
import { toMinor } from "@/money";

type Range = { from: string; to: string };

// What a period is compared with. A whole past month: the month before. The
// current month: its days so far, against the same days of the month before
// (a month in progress always looks thrifty against a whole one). Any other
// period: nothing.
export function comparison(period: Range, today: string) {
  const month = period.from.slice(0, 7);
  const whole = monthRange(month);
  if (period.from !== whole.from || period.to !== whole.to || whole.from > today) return null;
  const before = monthRange(shiftMonth(month, -1));
  if (whole.to < today) return { kind: "month" as const, current: whole, previous: before };
  const day = Number(today.slice(8, 10));
  const sameDay = `${before.from.slice(0, 8)}${String(day).padStart(2, "0")}`;
  return {
    kind: "days" as const,
    current: { from: whole.from, to: today },
    previous: { from: before.from, to: sameDay < before.to ? sameDay : before.to },
    elapsed: monthElapsed(today),
  };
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

// The change from `before` to `now` in whole percents, rounded towards zero;
// null when there was nothing before.
export function percentChange(now: string, before: string, exponent: number): number | null {
  const was = toMinor(before, exponent);
  if (was <= 0n) return null;
  return Number(((toMinor(now, exponent) - was) * 100n) / was);
}

// `part` as a share of `whole`, in whole percents; null when whole is none.
export function sharePercent(part: string, whole: string, exponent: number): number | null {
  const all = toMinor(whole, exponent);
  return all > 0n ? Number((toMinor(part, exponent) * 100n) / all) : null;
}

// The share of income not spent, in whole percents; null without income
// left over.
export function keptPercent(income: string, spent: string, exponent: number): number | null {
  const inMinor = toMinor(income, exponent);
  const outMinor = toMinor(spent, exponent);
  return inMinor > outMinor ? Number(((inMinor - outMinor) * 100n) / inMinor) : null;
}
