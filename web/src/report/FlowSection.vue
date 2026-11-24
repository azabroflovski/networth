<script setup lang="ts">
import { computed } from "vue";
import { useRoute } from "vue-router";
import { useLimitEditor } from "@/category/limit";
import { daysBetween, formatDay, formatMonthSince, monthRange } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { isZero, sumDecimals } from "@/lib/money";
import { money } from "@/lib/money/show";
import UiLink from "@/ui/UiLink.vue";
import UiMoney from "@/ui/UiMoney.vue";
import { store } from "@/workspace/store";
import CategoryTable from "./CategoryTable.vue";
import { ahead, flow, mostOfRise, percentChange, perMonth, type Row } from "./summary";
import type { ReportState } from "./useReport";
import { capital, sentence } from "./words";

// What came and went in the period: income, expenses and what is left, one
// sentence on spending against the period before; the categories of each
// side, spending with its limits (set in place on a whole month); in the
// current month, where the payments still due leave the net worth.
const props = defineProps<{ r: ReportState }>();
const {
  allTime,
  compare,
  estimated,
  data,
  expenses,
  exponent,
  income,
  incomes,
  load,
  month,
  periodTitle,
  range,
  short,
  shownIn,
  spent,
  thanWord,
  today,
  was,
  worth,
} = props.r;

// Reconciliations moved money too, outside income and expense: said once,
// with the way to them.
const corrections = computed(() => {
  const value = data.value?.adjustments;
  return value && !isZero(value) ? money(value, shownIn.value, { sign: "always" }) : null;
});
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

// Both tables keep the same columns, so they line up.
const limitColumn = computed(() => expenses.value.some((r) => r.limit));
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
// A category opens in the currency the report shows (?in kept).
const route = useRoute();
const link = (row: Row) =>
  row.id
    ? { name: "category", params: { id: row.id }, query: { in: route.query.in } }
    : { name: "transactions", query: { category: "none", ...range.value } };

// In the current month: where the payments still due leave the net worth,
// in their own currency.
const comingText = computed(() => {
  if (compare.value?.kind !== "days" || estimated.value || !worth.value) return "";
  const monthEnd = monthRange(today.slice(0, 7)).to;
  const thisMonth = store.due.filter((d) => d.due_on <= monthEnd);
  const next = ahead(thisMonth, shownIn.value, exponent.value);
  if (!next.payments) return "";
  const net = sumDecimals([worth.value.net, next.change]);
  const day = formatDay(monthEnd, locale.value);
  const text = sentence(t("report.forecast", { day, amount: short(net) }));
  return next.unknown ? `${text} ${t("report.no_amount", { count: next.unknown })}.` : text;
});
</script>

<template>
  <section class="part">
    <h2 class="title">{{ `${t("report.flow_title")} ${periodTitle}` }}</h2>
    <template v-if="!isZero(income) || !isZero(spent)">
      <dl class="figures">
        <div v-if="!isZero(income)">
          <dt>{{ t("report.income") }}</dt>
          <dd><UiMoney :value="income" :currency="shownIn" :whole="estimated" /></dd>
        </div>
        <div>
          <dt>{{ t("report.expenses") }}</dt>
          <dd><UiMoney :value="spent" :currency="shownIn" :whole="estimated" /></dd>
        </div>
        <div v-if="!isZero(income)">
          <dt>{{ deficit ? t("report.short") : t("report.left") }}</dt>
          <dd :class="{ down: deficit }">
            <UiMoney
              :value="balance.left.replace(/^-/, '')"
              :currency="shownIn"
              :whole="estimated"
            />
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
      :whole="estimated"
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
      :whole="estimated"
      :link="link"
      :than="thanTitle"
      side="income"
      :limit-column="limitColumn"
    />
    <p v-if="comingText" class="said">{{ comingText }}</p>
  </section>
</template>

<style scoped>
section {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}
.title {
  margin: 0 0 var(--space-1);
  color: var(--fg);
  font-size: var(--text-lg);
  font-weight: 600;
}
p {
  margin: 0;
}
.said {
  line-height: 1.5;
}
.table {
  margin-top: var(--space-4);
}
dt {
  margin: 0;
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 400;
}
.down {
  color: var(--danger);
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
