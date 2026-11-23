import type { DuePayment, IncomeExpenseReport, NetWorthReport } from "@/lib/api/types";
import { aheadOfMonth } from "@/category/story";
import { monthRange, shiftMonth } from "@/lib/dates";
import { isZero, toDecimal, toMinor } from "@/lib/money";

type Range = { from: string; to: string };
type Categories = IncomeExpenseReport["currencies"][number]["expense"]["categories"];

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
  const sameDay = `${before.from.slice(0, 8)}${today.slice(8, 10)}`;
  return {
    kind: "days" as const,
    current: { from: whole.from, to: today },
    previous: { from: before.from, to: sameDay < before.to ? sameDay : before.to },
  };
}

// The change from `before` to `now` in whole percents, rounded towards zero;
// null when there was nothing before.
export function percentChange(now: string, before: string, exponent: number): number | null {
  const was = toMinor(before, exponent);
  if (was <= 0n) return null;
  return Number(((toMinor(now, exponent) - was) * 100n) / was);
}

// What came in and went out, and what of it is left: its share of the
// income in whole percents (null without income or nothing left).
export function flow(income: string, spent: string, exponent: number) {
  const came = toMinor(income, exponent);
  const left = came - toMinor(spent, exponent);
  return {
    left: toDecimal(left, exponent),
    keptPercent: came > 0n && left > 0n ? Number((left * 100n) / came) : null,
  };
}

type Budget = {
  category_id: string;
  name: string;
  limit: string;
  remaining: string;
  percent: number;
};

// How a category moved against the period before: "▲ 9%", "▼ 8%", or, from
// twice as much, "▲ ×4" (`times`, rounded down); `same` within 3%.
export type Change =
  | { kind: "percent"; percent: number; up: boolean }
  | { kind: "times"; times: number }
  | { kind: "same" };

export type Row = {
  id: string | null;
  name: string;
  total: string;
  // Of everything on its side, in whole percents.
  share: number;
  change: Change | null;
  // The month's limit and what is left of it, or how far over; `ahead` when
  // more of it is gone than of the month (a month still going).
  limit: { amount: string; left: string; over: boolean; ahead: boolean } | null;
  subs: { id: string; name: string; total: string }[];
};

const byMinor = <T>(list: T[], minor: (item: T) => bigint) =>
  list.toSorted((a, b) => (minor(b) > minor(a) ? 1 : minor(b) < minor(a) ? -1 : 0));

export function changeOf(now: bigint, was: bigint): Change | null {
  if (was <= 0n) return null;
  if (now >= was * 2n) return { kind: "times", times: Number(now / was) };
  const percent = Number(((now - was) * 100n) / was);
  return Math.abs(percent) < 3
    ? { kind: "same" }
    : { kind: "percent", percent: Math.abs(percent), up: percent > 0 };
}

// The categories as the report's table: largest first, those with nothing
// left out unless they have a limit; each with its share, its change on
// `before` (when there is a period to compare with) and its limit.
export function rows(
  categories: Categories,
  exponent: number,
  noCategory: string,
  extra: { before?: Categories | null; budgets?: Budget[]; elapsed?: number } = {},
): Row[] {
  const minor = (v: string) => toMinor(v, exponent);
  const all = categories.reduce((sum, c) => sum + minor(c.total), 0n);
  const budgets = extra.budgets ?? [];
  const limited = budgets
    .filter((b) => !categories.some((c) => c.category_id === b.category_id))
    .map((b) => ({ category_id: b.category_id, name: b.name, total: "0", subcategories: [] }));
  const kept = [...categories, ...limited].filter(
    (c) => minor(c.total) > 0n || budgets.some((b) => b.category_id === c.category_id),
  );
  return byMinor(kept, (c) => minor(c.total)).map((c) => {
    const budget = budgets.find((b) => b.category_id === c.category_id);
    const was = extra.before?.find((x) => x.category_id === c.category_id);
    return {
      id: c.category_id ?? null,
      name: c.name ?? noCategory,
      total: c.total,
      share: all > 0n ? Number((minor(c.total) * 100n) / all) : 0,
      change: extra.before ? changeOf(minor(c.total), was ? minor(was.total) : 0n) : null,
      limit: budget
        ? {
            amount: budget.limit,
            left: budget.remaining.replace(/^-/, ""),
            over: budget.remaining.startsWith("-"),
            ahead: extra.elapsed !== undefined && aheadOfMonth(budget.percent, extra.elapsed),
          }
        : null,
      subs: byMinor(
        c.subcategories.filter((sub) => minor(sub.total) > 0n),
        (sub) => minor(sub.total),
      ).map((sub) => ({ id: sub.category_id, name: sub.name, total: sub.total })),
    };
  });
}

// The category that made most of a rise in spending: at least a third of it.
export function mostOfRise(now: Categories, before: Categories, exponent: number) {
  const was = (id: string | null | undefined) =>
    toMinor(before.find((c) => c.category_id === id)?.total ?? "0", exponent);
  const total = (list: Categories) => list.reduce((sum, c) => sum + toMinor(c.total, exponent), 0n);
  const rise = total(now) - total(before);
  if (rise <= 0n) return null;
  let best: { name: string | null | undefined; by: bigint } | null = null;
  for (const c of now) {
    const by = toMinor(c.total, exponent) - was(c.category_id);
    if (!best || by > best.by) best = { name: c.name, by };
  }
  return best && best.by * 3n >= rise ? (best.name ?? null) : null;
}

// How the net worth moved in a month against its usual pace (the average
// change of the months before, two at least), when it grew. A month still
// going is only said to be ahead when it already beat a usual month.
export function pace(
  points: { value: string }[],
  change: string,
  exponent: number,
  partial: boolean,
): "faster" | "slower" | "usual" | "already" | null {
  const months = points.length - 2;
  const now = toMinor(change, exponent);
  if (months < 2 || now <= 0n) return null;
  const first = toMinor(points[0]!.value, exponent);
  const lastBefore = toMinor(points.at(-2)!.value, exponent);
  const usual = (lastBefore - first) / BigInt(months);
  if (usual <= 0n) return partial ? null : "faster";
  if (partial) return now > usual ? "already" : null;
  if (now * 10n > usual * 12n) return "faster";
  if (now * 10n < usual * 8n) return "slower";
  return "usual";
}

// One currency's net worth at each point, from the first with any money:
// the empty months before say nothing.
export function series(points: NetWorthReport[], currency: string) {
  const all = points.map((p) => ({
    on: p.on,
    c: p.currencies.find((x) => x.currency === currency),
  }));
  const first = all.findIndex(({ c }) => c && !(isZero(c.assets) && isZero(c.liabilities)));
  return first < 0 ? [] : all.slice(first).map(({ on, c }) => ({ on, value: c?.net ?? "0" }));
}

// What the payments still due will do to the net worth in one currency: paid
// out, coming in, and how many have no amount yet (left out). A transfer
// between own accounts changes nothing.
export function ahead(due: DuePayment[], currency: string, exponent: number) {
  let out = 0n;
  let into = 0n;
  let unknown = 0;
  let payments = 0;
  for (const { recurring: r } of due) {
    if (r.currency !== currency || r.type === "transfer") continue;
    payments += 1;
    if (!r.amount) unknown += 1;
    else if (r.type === "income") into += toMinor(r.amount, exponent);
    else out += toMinor(r.amount, exponent);
  }
  return {
    payments,
    unknown,
    out: toDecimal(out, exponent),
    in: toDecimal(into, exponent),
    change: toDecimal(into - out, exponent),
  };
}

// An amount a month, over `days` days (a month taken as 30.44 days), rounded
// towards zero to the minor unit.
export function perMonth(amount: string, days: number, exponent: number): string {
  return toDecimal((toMinor(amount, exponent) * 3044n) / (BigInt(days) * 100n), exponent);
}
