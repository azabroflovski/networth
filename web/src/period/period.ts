import { computed } from "vue";
import { useRoute, useRouter } from "vue-router";
import { formatMonth, localDate, monthRange, shiftDays, shiftMonth } from "@/lib/dates";

// The days a list or a report shows: from–to, both included, or all time
// (null). Any bounded period loads whole, so its totals hold; all time comes
// in pages.
export type Period = { from: string; to: string } | null;

const days = (from: string, to: string) =>
  Math.round((Date.parse(`${to}T00:00:00Z`) - Date.parse(`${from}T00:00:00Z`)) / 86_400_000) + 1;

// The month the period is exactly, if it is one.
export function wholeMonth(period: Period): string | null {
  if (!period) return null;
  const month = period.from.slice(0, 7);
  const { from, to } = monthRange(month);
  return period.from === from && period.to === to ? month : null;
}

// A whole calendar year: its number ("2026"), else null.
export function wholeYear(period: Period): string | null {
  if (!period) return null;
  const year = period.from.slice(0, 4);
  return period.from === `${year}-01-01` && period.to === `${year}-12-31` ? year : null;
}

export const yearRange = (year: string) => ({ from: `${year}-01-01`, to: `${year}-12-31` });

// Monday to Sunday, the week of `date`.
export function weekOf(date: string): { from: string; to: string } {
  const [y = 0, m = 1, d = 1] = date.split("-").map(Number);
  const weekday = (new Date(y, m - 1, d).getDay() + 6) % 7;
  const from = shiftDays(date, -weekday);
  return { from, to: shiftDays(from, 6) };
}

export type Preset =
  | "today"
  | "yesterday"
  | "this_week"
  | "last_week"
  | "this_month"
  | "last_month"
  | "this_year"
  | "last_year";

export function preset(name: Preset, today: string): { from: string; to: string } {
  const month = today.slice(0, 7);
  switch (name) {
    case "today":
      return { from: today, to: today };
    case "yesterday": {
      const day = shiftDays(today, -1);
      return { from: day, to: day };
    }
    case "this_week":
      return weekOf(today);
    case "last_week":
      return weekOf(shiftDays(today, -7));
    case "this_month":
      return monthRange(month);
    case "last_month":
      return monthRange(shiftMonth(month, -1));
    case "this_year":
      return yearRange(today.slice(0, 4));
    case "last_year":
      return yearRange(String(Number(today.slice(0, 4)) - 1));
  }
}

// The next or previous period of the same length: a year steps by years and
// a month by months (they differ in days), any other period by its days.
export function shiftPeriod(period: { from: string; to: string }, step: 1 | -1) {
  const year = wholeYear(period);
  if (year) return yearRange(String(Number(year) + step));
  const month = wholeMonth(period);
  if (month) return monthRange(shiftMonth(month, step));
  const length = days(period.from, period.to) * step;
  return { from: shiftDays(period.from, length), to: shiftDays(period.to, length) };
}

// "2026", "Ноябрь 2026", "14 нояб.", "3–10 нояб.", "28 окт. – 3 нояб.", with the
// year where it is not this one.
export function periodLabel(period: { from: string; to: string }, locale: string, today: string) {
  const year = wholeYear(period);
  if (year) return year;
  const month = wholeMonth(period);
  if (month) return formatMonth(month, locale);
  const date = (iso: string, withMonth = true) => {
    const [y = 0, m = 1, d = 1] = iso.split("-").map(Number);
    return new Intl.DateTimeFormat(locale, {
      day: "numeric",
      ...(withMonth ? { month: "short" } : {}),
      ...(iso.slice(0, 4) !== today.slice(0, 4) && withMonth ? { year: "numeric" } : {}),
    }).format(new Date(y, m - 1, d));
  };
  if (period.from === period.to) return date(period.from);
  if (period.from.slice(0, 7) === period.to.slice(0, 7))
    return `${date(period.from, false)}–${date(period.to)}`;
  return `${date(period.from)} – ${date(period.to)}`;
}

// The period lives in the address next to the filters: ?from=…&to=… or
// ?period=all; the current month without either. Filters look within it.
export function usePeriod() {
  const route = useRoute();
  const router = useRouter();
  const iso = /^\d{4}-\d{2}-\d{2}$/;

  // The same period stays the same object, so a change elsewhere in the
  // query (?settings=…) does not load the page again.
  const period = computed<Period>((before) => {
    const now = readPeriod();
    return now && before && now.from === before.from && now.to === before.to ? before : now;
  });
  function readPeriod(): Period {
    if (route.query.period === "all") return null;
    const { from, to } = route.query;
    if (typeof from === "string" && typeof to === "string" && iso.test(from) && iso.test(to))
      return from <= to ? { from, to } : { from: to, to: from };
    return monthRange(localDate().slice(0, 7));
  }

  const allTime = computed(() => period.value === null);
  // As API parameters: none for all time.
  const range = computed(() => period.value ?? {});
  function go(next: Period) {
    const { from: _f, to: _t, period: _p, ...rest } = route.query;
    router.replace({
      query: next ? { ...rest, from: next.from, to: next.to } : { ...rest, period: "all" },
    });
  }

  return {
    period,
    allTime,
    range,
    set: go,
    setAllTime: () => go(null),
    shift: (step: 1 | -1) => period.value && go(shiftPeriod(period.value, step)),
  };
}
