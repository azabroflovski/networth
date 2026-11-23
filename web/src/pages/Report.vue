<script setup lang="ts">
import { PhPlus } from "@phosphor-icons/vue";
import { computed, ref, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import type { BudgetReport, IncomeExpenseReport, NetWorthReport } from "@/lib/api/types";
import CurrencyMenu from "@/rates/CurrencyMenu.vue";
import PeriodSwitch from "@/period/PeriodSwitch.vue";
import { mostAccountsFirst, useMoneyView } from "@/rates/choice";
import { budgetReport, incomeExpense, netWorthHistory, netWorthOn } from "@/workspace/reports";
import { exponentOf } from "@/lib/money";
import { store } from "@/workspace/store";
import { transactionTotals } from "@/workspace/transactions";
import {
  daysBetween,
  formatDay,
  formatDate,
  formatMonthSince,
  formatMonthName,
  formatMonthOf,
  localDate,
  monthRange,
  shiftDays,
} from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { isZero, negate, sumDecimals } from "@/lib/money";
import { money } from "@/lib/money/show";
import { failedToLoad } from "@/ui/notice";
import EmptyMonth from "@/transactions/EmptyMonth.vue";
import { useLimitEditor } from "@/category/limit";
import { monthElapsed } from "@/category/story";
import { usePeriod, wholeMonth } from "@/period/period";
import CategoryTable from "@/report/CategoryTable.vue";
import {
  ahead,
  comparison,
  flow,
  mostOfRise,
  pace,
  percentChange,
  perMonth,
  type Row,
  rows,
  series,
} from "@/report/summary";
import TrendChart from "@/report/TrendChart.vue";
import { isOpenOwn } from "@/accounts/own";
import { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import { session } from "@/app/session";
import UiButton from "@/ui/UiButton.vue";
import UiLink from "@/ui/UiLink.vue";
import UiCallout from "@/ui/UiCallout.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiEmpty from "@/ui/UiEmpty.vue";
import UiLoading from "@/ui/UiLoading.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";

// The period at a glance: figures in their places, short ("57,2 млн", the
// exact one on hover), and under each block at most one sentence on what
// they mean, with at most one figure in it and none repeated from beside it:
// the net worth and its pace, with its last 12 months; income, expenses and
// what is left, and what drove spending up; the categories, and those over
// their limit; in the current month, where the payments still due will
// leave the net worth. One currency at a time, or all of it in the base
// currency by the rates.
const router = useRouter();
const route = useRoute();
const { period, set: setPeriod } = usePeriod();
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

const currencies = computed(() =>
  mostAccountsFirst(
    [
      ...new Set([
        ...store.netWorth
          .filter((c) => !isZero(c.assets) || !isZero(c.liabilities))
          .map((c) => c.currency),
        ...(report.value?.currencies.map((c) => c.currency) ?? []),
      ]),
    ],
    (c) => c,
  ),
);
const { chosen, allIn, shownIn, all } = useMoneyView(currencies);
const exponent = computed(() => exponentOf(shownIn.value));

async function load() {
  const into = allIn.value;
  try {
    // All time needs where history begins before anything else.
    const whole = allTime.value ? await netWorthHistory(today, 60, undefined, into) : null;
    if (whole) startedOn.value = whole.started_on;
    if (!started.value) {
      report.value = null;
      return;
    }
    const { from, to } = range.value;
    const previous = compare.value?.previous;
    const [r, p, b, start, points] = await Promise.all([
      incomeExpense(from, to, undefined, into),
      previous ? incomeExpense(previous.from, previous.to, undefined, into) : null,
      month.value ? budgetReport(month.value, into) : null,
      // All time counts from the end of its first day, the opening balances
      // in: they were there, not earned.
      netWorthOn(allTime.value ? from : shiftDays(from, -1), undefined, into),
      whole ?? netWorthHistory(to, 12, undefined, into),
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
watch([period, chosen, () => session.workspaceId], load, { immediate: true });

const inShown = <T extends { currency: string }>(list: T[] | undefined) =>
  list?.find((c) => c.currency === shownIn.value);
const data = computed(() => inShown(report.value?.currencies));
const was = computed(() => inShown(before.value?.currencies));
const income = computed(() => data.value?.income.total ?? "0");
// Reconciliations moved money too, outside income and expense: said once,
// with the way to them.
const corrections = computed(() => {
  const value = data.value?.adjustments;
  return value && !isZero(value) ? money(value, shownIn.value, { sign: "always" }) : null;
});
const spent = computed(() => data.value?.expense.total ?? "0");
// An amount in a sentence: short, without its sign or currency.
const short = (value: string) => money(value, shownIn.value, { sign: "never", code: false });
const capital = (text: string) => text.charAt(0).toUpperCase() + text.slice(1);
// A sentence ends with one full stop, even after an amount that ends with
// its own ("… на 143,7 тыс.").
const sentence = (text: string) => (text.endsWith(".") ? text : `${text}.`);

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

// The net worth at the period's end, how it moved, and at what pace.
const points = computed(() => series(history.value, shownIn.value));
const worth = computed(() => {
  const end = inShown(history.value.at(-1)?.currencies)?.net;
  if (end === undefined || !worthStart.value) return null;
  const start = inShown(worthStart.value.currencies)?.net ?? "0";
  return { net: end, change: sumDecimals([end, negate(start)]) };
});
const worthText = computed(() => {
  const w = worth.value;
  if (!w) return "";
  const when = capital(periodWord.value);
  if (isZero(w.change)) return t("report.worth_same", { when });
  const key = w.change.startsWith("-") ? "report.worth_fell" : "report.worth_grew";
  const text = t(key, { when, amount: short(w.change) });
  const p = compare.value
    ? pace(points.value, w.change, exponent.value, compare.value.kind === "days")
    : null;
  if (p) return sentence(`${text} — ${t(`report.pace_${p}`)}`);
  // Fell, and one category took most of the spending: say which.
  const top = expenses.value[0];
  if (w.change.startsWith("-") && top?.id && top.share >= 40)
    return sentence(`${text} — ${t("report.mostly", { name: top.name })}`);
  return sentence(text);
});
const missing = computed(() =>
  allIn.value
    ? [
        ...new Set([
          ...(history.value.at(-1)?.conversion?.missing ?? []),
          ...(report.value?.conversion?.missing ?? []),
        ]),
      ]
    : [],
);
const pickMonth = (i: number) => {
  const on = points.value[i]?.on;
  if (on) setPeriod(monthRange(on.slice(0, 7)));
};

// Income, expenses, what is left; spending against the period before, and
// what drove it up.
const balance = computed(() => flow(income.value, spent.value, exponent.value));
const deficit = computed(() => balance.value.left.startsWith("-"));
// All time, what is left is said as a month's average: years of totals say
// little. Over two months at least.
const averageText = computed(() => {
  const days = daysBetween(range.value.from, range.value.to) + 1;
  if (!allTime.value || days < 60 || isZero(balance.value.left)) return "";
  const amount = short(perMonth(balance.value.left, days, exponent.value));
  return sentence(t(deficit.value ? "report.short_average" : "report.saving_average", { amount }));
});
const spentText = computed(() => {
  if (averageText.value) return averageText.value;
  if (!was.value || !data.value) return "";
  const change = percentChange(spent.value, was.value.expense.total, exponent.value);
  if (change === null) return "";
  const than = thanWord.value;
  if (Math.abs(change) < 5) return sentence(t("report.spent_same", { than }));
  const key = change > 0 ? "report.spent_more" : "report.spent_less";
  const text = t(key, { percent: Math.abs(change), than });
  const name =
    change > 0
      ? mostOfRise(data.value.expense.categories, was.value.expense.categories, exponent.value)
      : null;
  return sentence(name ? `${text} — ${t("report.mostly", { name })}` : text);
});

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
    [expenses.value.some((r) => !r.id) || incomes.value.some((r) => !r.id), range.value] as const,
  async ([any, { from, to }]) => {
    unsorted.value = 0;
    if (!any) return;
    unsorted.value =
      (await transactionTotals({ from, to, category_id: "none" }).catch(() => null))?.count ?? 0;
  },
);
// Both tables keep the same columns, so they line up.
const limitColumn = computed(() => expenses.value.some((r) => r.limit));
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
// Limits set in place, on a whole month: from that month on.
const limitEditor = useLimitEditor({
  currency: () => shownIn.value,
  month: () => month.value!,
  reload: load,
});
const since = computed(() => (month.value ? formatMonthSince(month.value, locale.value) : ""));
// Said once under the table, only when some are over.
const overText = computed(() => {
  const over = expenses.value.filter((r) => r.limit?.over).map((r) => r.name);
  if (!over.length) return "";
  return sentence(
    t(over.length > 1 ? "report.limits_over" : "report.limit_over_one", { names: over.join(", ") }),
  );
});
// What the change column compares with, said on its title: "за октябрь".
const thanTitle = computed(() => (compare.value ? capital(thanWord.value) : undefined));
const link = (row: Row) =>
  row.id
    ? {
        name: "category",
        params: { id: row.id },
        query: chosen.value ? { currency: chosen.value } : {},
      }
    : { name: "transactions", query: { category: "none", ...range.value } };

// In the current month: where the payments still due leave the net worth,
// in their own currency.
const comingText = computed(() => {
  if (compare.value?.kind !== "days" || allIn.value || !worth.value) return "";
  const monthEnd = monthRange(today.slice(0, 7)).to;
  const thisMonth = store.due.filter((d) => d.due_on <= monthEnd);
  const next = ahead(thisMonth, shownIn.value, exponent.value);
  if (!next.payments) return "";
  const net = sumDecimals([worth.value.net, next.change]);
  const day = formatDay(monthEnd, locale.value);
  const text = sentence(t("report.forecast", { day, amount: short(net) }));
  return next.unknown ? `${text} ${t("report.no_amount", { count: next.unknown })}.` : text;
});

const hasAccount = computed(() => store.accounts.some(isOpenOwn));
// The whole period before the first operation: nothing to tell but that.
const beforeStart = computed(
  () => !!report.value && !!startedOn.value && range.value.to < startedOn.value,
);
const nothing = computed(
  () => report.value && !worth.value && expenses.value.length === 0 && incomes.value.length === 0,
);
</script>

<template>
  <UiPageHeader>
    {{ t("nav.report") }}
    <template #actions>
      <PeriodSwitch v-if="store.hasTransactions !== false" allow-all-time />
      <CurrencyMenu v-model="chosen" :currencies="currencies" :all="all" />
    </template>
  </UiPageHeader>
  <!-- Nothing yet: what the report will be, and the first step towards it,
       an account before anything can be written. -->
  <UiEmpty
    v-if="store.hasTransactions === false"
    :title="t('empty.report')"
    :text="t(hasAccount ? 'empty.report_text' : 'empty.report_no_account')"
  >
    <UiButton
      v-if="hasAccount"
      variant="primary"
      @click="router.push({ name: 'transactions', query: { entry: 'new' } })"
    >
      <PhPlus /> {{ t("empty.write") }}
    </UiButton>
    <UiButton v-else variant="primary" @click="newAccountDialog.open = true">
      <PhPlus /> {{ t("empty.add_account") }}
    </UiButton>
  </UiEmpty>
  <!-- Before history began: say so, and where it begins. -->
  <p v-else-if="beforeStart" class="before">
    {{ t("report.before_start", { day: formatDate(startedOn!, locale) }) }}
    <UiLink arrow @click="setPeriod(monthRange(startedOn!.slice(0, 7)))">{{
      t("report.to_start")
    }}</UiLink>
  </p>
  <EmptyMonth
    v-else-if="!started || nothing"
    :title="
      capital(t(started ? 'report.empty_period' : 'report.empty_future', { period: periodTitle }))
    "
  />
  <UiLoading v-else-if="!report" />
  <div v-else class="report">
    <!-- What needs doing for the report to be whole: one thing at a time. -->
    <UiCallout
      v-if="missing.length"
      :action="t('callout.add_rate')"
      :to="{ query: { ...route.query, settings: 'rates' } }"
    >
      {{ t("callout.no_rate", { codes: missing.join(", ") }) }}
    </UiCallout>
    <UiCallout
      v-else-if="unsorted"
      :action="t('report.sort_out')"
      :to="{ name: 'transactions', query: { category: 'none', ...range } }"
    >
      {{ t("callout.unsorted", { n: unsorted }) }}
    </UiCallout>
    <!-- What there is at the period's end, and how it got there. -->
    <section v-if="worth" class="part">
      <h2 class="title">{{ t("report.networth", { day: formatDay(range.to, locale) }) }}</h2>
      <UiMoney class="big" :value="worth.net" :currency="shownIn" :approx="!!allIn" />
      <p class="said">{{ worthText }}</p>
      <!-- Two points are not a trend yet. The last one is the period's. -->
      <TrendChart
        v-if="points.length > 2"
        :points="points"
        :currency="shownIn"
        :exponent="exponent"
        @select="pickMonth"
      />
    </section>

    <!-- What came and went in the period, and on what. -->
    <section class="part">
      <h2 class="title">{{ `${t("report.flow_title")} ${periodTitle}` }}</h2>
      <template v-if="!isZero(income) || !isZero(spent)">
        <dl class="figures">
          <div v-if="!isZero(income)">
            <dt>{{ t("report.income") }}</dt>
            <dd><UiMoney :value="income" :currency="shownIn" /></dd>
          </div>
          <div>
            <dt>{{ t("report.expenses") }}</dt>
            <dd><UiMoney :value="spent" :currency="shownIn" /></dd>
          </div>
          <div v-if="!isZero(income)">
            <dt>{{ deficit ? t("report.short") : t("report.left") }}</dt>
            <dd :class="{ down: deficit }">
              <UiMoney :value="balance.left.replace(/^-/, '')" :currency="shownIn" />
              <span v-if="balance.keptPercent !== null" class="share"
                >{{ balance.keptPercent }}%</span
              >
            </dd>
          </div>
        </dl>
        <p v-if="spentText" class="said">{{ spentText }}</p>
      </template>
      <p v-else class="quiet">{{ t("report.no_flow") }}</p>
      <p v-if="corrections" class="quiet">
        {{ t("balance.in_report", { amount: corrections }) }}
        <UiLink arrow :to="{ name: 'transactions', query: { type: 'adjustment', ...range } }">{{
          t("balance.see")
        }}</UiLink>
      </p>

      <CategoryTable
        v-if="expenses.length"
        class="table"
        :title="t('report.expenses')"
        :rows="expenses"
        :currency="shownIn"
        :link="link"
        :than="thanTitle"
        side="expense"
        :limit-column="limitColumn"
        :editor="month ? limitEditor : undefined"
        :since="since"
      />
      <p v-if="overText" class="said down">{{ overText }}</p>
      <CategoryTable
        v-if="incomes.length"
        class="table"
        :title="t('report.income')"
        :rows="incomes"
        :currency="shownIn"
        :link="link"
        :than="thanTitle"
        side="income"
        :limit-column="limitColumn"
      />
      <p v-if="comingText" class="said">{{ comingText }}</p>
    </section>
  </div>
</template>

<style scoped>
.report {
  display: flex;
  flex-direction: column;
  gap: var(--space-6);
}
/* Two parts, each under its own title: what there is, and what the period
   did; a line between them. */
.part + .part {
  padding-top: var(--space-6);
  border-top: 1px solid var(--rule);
}
.title {
  margin: 0 0 var(--space-1);
  color: var(--fg);
  font-size: var(--text-lg);
  font-weight: 600;
}
.table {
  margin-top: var(--space-4);
}
section {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}
.label,
dt {
  margin: 0;
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 400;
}
p {
  margin: 0;
}
.big {
  font-size: var(--text-figure);
  letter-spacing: var(--tracking-tight);
  font-weight: 600;
}
.said {
  line-height: 1.5;
}
.down {
  color: var(--danger);
}
.before {
  margin: 0;
  color: var(--muted);
}
.quiet {
  color: var(--muted);
  font-size: var(--text-sm);
}
.figures {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-4) var(--space-6);
  margin: 0;
}
dd {
  margin: var(--space-1) 0 0;
  font-size: var(--text-xl);
  font-weight: 600;
}
.share {
  margin-left: var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 400;
}
</style>
