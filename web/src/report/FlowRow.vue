<script setup lang="ts">
import { computed } from "vue";
import { daysBetween } from "@/lib/dates";
import { t } from "@/lib/i18n";
import { isZero } from "@/lib/money";
import { money } from "@/lib/money/show";
import UiLink from "@/ui/UiLink.vue";
import UiMoney from "@/ui/UiMoney.vue";
import { flow, mostOfRise, percentChange, perMonth } from "./summary";
import type { ReportState } from "./useReport";

// What came and went in the period, under the net worth: three figures in
// a row, each under its word (came, went, what is left with its share),
// not a sentence of them. Under them, one quiet sentence: spending against
// the period before (all time: what is left a month on average);
// reconciliations said apart. The one income category, if only one, under
// its figure.
const props = defineProps<{ r: ReportState }>();
const {
  allTime,
  estimated,
  data,
  exponent,
  income,
  incomes,
  range,
  short,
  shownIn,
  spent,
  thanWord,
  was,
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
  return t(deficit.value ? "report.short_average" : "report.saving_average", { amount });
});
const spentText = computed(() => {
  if (averageText.value) return averageText.value;
  if (!was.value || !data.value) return "";
  const change = percentChange(spent.value, was.value.expense.total, exponent.value);
  if (change === null) return "";
  const than = thanWord.value;
  if (Math.abs(change) < 5) return t("report.spent_same", { than });
  const key = change > 0 ? "report.spent_more" : "report.spent_less";
  const text = t(key, { percent: Math.abs(change), than });
  const name =
    change > 0
      ? mostOfRise(data.value.expense.categories, was.value.expense.categories, exponent.value)
      : null;
  return name ? `${text} — ${t("report.mostly", { name })}` : text;
});

const only = computed(() =>
  incomes.value.length === 1 && incomes.value[0]!.id ? incomes.value[0]!.name : "",
);
</script>

<template>
  <section class="flow">
    <div v-if="!isZero(income) || !isZero(spent)" class="figures">
      <div v-if="!isZero(income)" class="figure">
        <span class="label">{{ t("report.came") }}</span>
        <UiMoney class="value" :value="income" :currency="shownIn" :whole="estimated" />
        <span v-if="only" class="sub">{{ only }}</span>
      </div>
      <div class="figure">
        <span class="label">{{ t("report.went") }}</span>
        <UiMoney class="value" :value="spent" :currency="shownIn" :whole="estimated" />
      </div>
      <div v-if="!isZero(income)" class="figure" :class="{ down: deficit }">
        <span class="label">{{ t(deficit ? "report.short" : "report.left") }}</span>
        <span class="value"
          ><UiMoney
            :value="balance.left.replace(/^-/, '')"
            :currency="shownIn"
            :whole="estimated"
          /><span v-if="!deficit && balance.keptPercent !== null" class="share">
            · {{ balance.keptPercent }}%</span
          ></span
        >
      </div>
    </div>
    <p v-else class="quiet">{{ t("report.no_flow") }}</p>
    <p v-if="spentText" class="note">{{ spentText }}</p>
    <p v-if="corrections" class="note quiet">
      {{ t("balance.in_report", { amount: corrections }) }}
      <UiLink arrow :to="{ name: 'transactions', query: { type: 'adjustment', ...range } }">{{
        t("balance.see")
      }}</UiLink>
    </p>
  </section>
</template>

<style scoped>
.flow {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}
.figures {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: var(--space-4);
  margin-bottom: var(--space-1);
}
.figure {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}
.label,
.sub {
  color: var(--muted);
}
.sub {
  font-size: var(--text-meta);
}
.value {
  font-size: var(--text-xl);
  font-weight: 600;
  letter-spacing: var(--tracking-tight);
  white-space: nowrap;
}
.share {
  color: var(--muted);
  font-size: var(--text-lg);
  font-weight: 500;
}
.down .value {
  color: var(--danger);
}
.note {
  margin: 0;
  color: var(--secondary);
}
.quiet {
  margin: 0;
  color: var(--muted);
}
@container (max-width: 480px) {
  .value {
    font-size: var(--text-lg);
  }
}
</style>
