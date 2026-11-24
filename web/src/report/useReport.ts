import { computed, ref, watch } from "vue";
import type { BudgetReport, IncomeExpenseReport, NetWorthReport } from "@/lib/api/types";
import { session } from "@/app/session";
import { monthElapsed } from "@/category/story";
import {
  formatDay,
  formatMonthName,
  formatMonthOf,
  formatMonthSince,
  localDate,
  shiftDays,
} from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { exponentOf, negate, sumDecimals } from "@/lib/money";
import { money } from "@/lib/money/show";
import { usePeriod, wholeMonth } from "@/period/period";
import { failedToLoad } from "@/app/notice";
import { budgetReport, incomeExpense, netWorthHistory, netWorthOn } from "@/workspace/reports";
import { transactionTotals } from "@/workspace/transactions";
import { useReportScope } from "./scope";
import { comparison, rows, series } from "./summary";

// What the report page shows, loaded for the period, the accounts and the
// currency chosen (scope.ts): the period and the one before it to compare
// with, income and expense by category, the net worth at its start and month
// by month, the limits. All of it in one currency, by the rates where needed.
export function useReport() {
  const { period } = usePeriod();
  const today = localDate();
  // All time: from the day history begins (the first operation, told by the
  // net worth history) to today.
  const allTime = computed(() => period.value === null);
  const startedOn = ref<string | null>(null);
  const shown = computed(() => period.value ?? { from: startedOn.value ?? today, to: today });
  const compare = computed(() => comparison(shown.value, today));
  // Up to today at the latest.
  const range = computed(() => {
    const { from, to } = compare.value?.current ?? shown.value;
    return { from, to: to < today ? to : today };
  });
  const started = computed(() => range.value.from <= today);
  const month = computed(() => wholeMonth(shown.value));

  const report = ref<IncomeExpenseReport | null>(null);
  const before = ref<IncomeExpenseReport | null>(null);
  const budgets = ref<BudgetReport["budgets"]>([]);
  const worthStart = ref<NetWorthReport | null>(null);
  const history = ref<NetWorthReport[]>([]);

  const scope = useReportScope();
  const { accountIds, shownIn } = scope;
  const exponent = computed(() => exponentOf(shownIn.value));

  async function load() {
    const into = shownIn.value;
    if (!into) return;
    // All accounts: none named, so the server counts every one.
    const ids = accountIds.value.length ? accountIds.value : undefined;
    try {
      // All time needs where history begins before anything else.
      const whole = allTime.value ? await netWorthHistory(today, 60, ids, into) : null;
      if (whole) startedOn.value = whole.started_on;
      if (!started.value) {
        report.value = null;
        return;
      }
      const { from, to } = range.value;
      const previous = compare.value?.previous;
      const [r, p, b, start, points] = await Promise.all([
        incomeExpense(from, to, ids, into),
        previous ? incomeExpense(previous.from, previous.to, ids, into) : null,
        // Limits are the workspace's: against some accounts they would mislead.
        month.value && !ids ? budgetReport(month.value, into) : null,
        // All time counts from the end of its first day, the opening balances
        // in: they were there, not earned.
        netWorthOn(allTime.value ? from : shiftDays(from, -1), ids, into),
        whole ?? netWorthHistory(to, 12, ids, into),
      ]);
      report.value = r;
      before.value = p;
      budgets.value = b?.budgets ?? [];
      worthStart.value = start;
      history.value = points.points;
      startedOn.value = points.started_on;
    } catch (e) {
      failedToLoad(e);
    }
  }
  watch([period, shownIn, accountIds, () => session.workspaceId], load, { immediate: true });

  const inShown = <T extends { currency: string }>(list: T[] | undefined) =>
    list?.find((c) => c.currency === shownIn.value);
  const data = computed(() => inShown(report.value?.currencies));
  const was = computed(() => inShown(before.value?.currencies));
  const income = computed(() => data.value?.income.total ?? "0");
  const spent = computed(() => data.value?.expense.total ?? "0");
  // An amount in a sentence: short, without its sign or currency; an
  // estimate without a zero fraction.
  const short = (value: string) =>
    money(value, shownIn.value, { sign: "never", code: false, whole: estimated.value });
  // "за ноябрь", "с 3 октября"; all time, "с декабря 2025".
  const periodWord = computed(() => {
    if (allTime.value)
      return t("report.since", {
        day: formatMonthSince(range.value.from.slice(0, 7), locale.value),
      });
    const c = compare.value;
    if (c)
      return t("report.for_month", {
        month: formatMonthName(c.current.from.slice(0, 7), locale.value),
      });
    return t("report.since", { day: formatDay(range.value.from, locale.value) });
  });
  // "в октябре", "за те же дни октября".
  const thanWord = computed(() => {
    const c = compare.value;
    if (!c) return "";
    const m = c.previous.from.slice(0, 7);
    return c.kind === "month"
      ? t("report.than_month", { month: formatMonthName(m, locale.value) })
      : t("report.than_days", { month: formatMonthOf(m, locale.value) });
  });

  const points = computed(() => series(history.value, shownIn.value));
  const worth = computed(() => {
    const end = inShown(history.value.at(-1)?.currencies)?.net;
    if (end === undefined || !worthStart.value) return null;
    const start = inShown(worthStart.value.currencies)?.net ?? "0";
    return { net: end, change: sumDecimals([end, negate(start)]) };
  });
  const missing = computed(() => [
    ...new Set([
      ...(history.value.at(-1)?.conversion?.missing ?? []),
      ...(report.value?.conversion?.missing ?? []),
    ]),
  ]);
  // Some of it came in by the rates: its figures are estimates ("≈").
  const estimated = computed(
    () =>
      (history.value.at(-1)?.conversion?.rates.length ?? 0) > 0 ||
      (report.value?.conversion?.rates.length ?? 0) > 0,
  );
  const noCategory = computed(() => t("transaction.no_category"));
  // The tables: each side's categories, compared with the period before when
  // there is one; spending with the month's limits.
  const own = computed(() => budgets.value.filter((b) => b.currency === shownIn.value));
  const expenses = computed(() =>
    rows(data.value?.expense.categories ?? [], exponent.value, noCategory.value, {
      before: compare.value ? (was.value?.expense.categories ?? []) : null,
      budgets: own.value,
      elapsed: compare.value?.kind === "days" ? monthElapsed(today) : undefined,
    }),
  );
  const incomes = computed(() =>
    rows(data.value?.income.categories ?? [], exponent.value, noCategory.value, {
      before: compare.value ? (was.value?.income.categories ?? []) : null,
    }),
  );
  // Operations in no category in the period, counted when the tables have
  // such money: the report by category is not whole without them.
  const unsorted = ref(0);
  watch(
    () =>
      [
        expenses.value.some((r) => !r.id) || incomes.value.some((r) => !r.id),
        range.value,
        accountIds.value,
      ] as const,
    // Counted for all the accounts or one: the list filters by one only.
    async ([any, { from, to }, ids]) => {
      unsorted.value = 0;
      if (!any || ids.length > 1) return;
      const account_id = ids[0];
      unsorted.value =
        (await transactionTotals({ from, to, account_id, category_id: "none" }).catch(() => null))
          ?.count ?? 0;
    },
  );
  // The period as the second section's title says it: "за ноябрь", "за всё
  // время", "с 3 по 20 октября".
  const periodTitle = computed(() => {
    if (allTime.value) return t("report.for_all");
    if (compare.value) return periodWord.value;
    // A month not begun yet is still named as a month.
    if (month.value)
      return t("report.for_month", { month: formatMonthName(month.value, locale.value) });
    const { from, to } = started.value ? range.value : shown.value;
    return t("report.from_to", {
      from: formatDay(from, locale.value),
      to: formatDay(to, locale.value),
    });
  });

  return {
    today,
    allTime,
    startedOn,
    shown,
    compare,
    range,
    started,
    month,
    report,
    scope,
    shownIn,
    estimated,
    exponent,
    load,
    data,
    was,
    income,
    spent,
    short,
    periodWord,
    thanWord,
    points,
    worth,
    missing,
    expenses,
    incomes,
    unsorted,
    periodTitle,
  };
}

export type ReportState = ReturnType<typeof useReport>;
