<script setup lang="ts">
import { computed } from "vue";
import { daysBetween } from "@/lib/dates";
import { t } from "@/lib/i18n";
import { isZero } from "@/lib/money";
import { money } from "@/lib/money/show";
import UiLink from "@/ui/UiLink.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiSection from "@/ui/UiSection.vue";
import UiTile from "@/ui/UiTile.vue";
import { flow, mostOfRise, percentChange, perMonth } from "./summary";
import type { ReportState } from "./useReport";
import { sentence } from "./words";

// What came and went in the period: income, expenses and what is left as
// tiles, and under them one sentence on spending against the period before
// (all time: what is left a month on average); reconciliations said apart.
const props = defineProps<{ r: ReportState }>();
const {
  allTime,
  estimated,
  data,
  exponent,
  income,
  periodTitle,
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
</script>

<template>
  <UiSection :title="`${t('report.flow_title')} ${periodTitle}`">
    <template v-if="!isZero(income) || !isZero(spent)">
      <div class="tiles">
        <UiTile v-if="!isZero(income)" :label="t('report.income')">
          <UiMoney :value="income" :currency="shownIn" :whole="estimated" />
        </UiTile>
        <UiTile :label="t('report.expenses')">
          <UiMoney :value="spent" :currency="shownIn" :whole="estimated" />
        </UiTile>
        <UiTile
          v-if="!isZero(income)"
          :label="
            balance.keptPercent !== null
              ? `${t(deficit ? 'report.short' : 'report.left')} · ${balance.keptPercent}%`
              : t(deficit ? 'report.short' : 'report.left')
          "
          :class="{ down: deficit }"
        >
          <UiMoney :value="balance.left.replace(/^-/, '')" :currency="shownIn" :whole="estimated" />
        </UiTile>
      </div>
    </template>
    <p v-else class="quiet">{{ t("report.no_flow") }}</p>
    <template v-if="spentText || corrections" #note>
      <span v-if="spentText">{{ spentText }}</span>
      <span v-if="corrections" class="quiet">
        {{ t("balance.in_report", { amount: corrections }) }}
        <UiLink arrow :to="{ name: 'transactions', query: { type: 'adjustment', ...range } }">{{
          t("balance.see")
        }}</UiLink>
      </span>
    </template>
  </UiSection>
</template>

<style scoped>
.tiles {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: var(--space-3);
}
.down :deep(.figure) {
  color: var(--danger);
}
.quiet {
  margin: 0;
  color: var(--muted);
}
span.quiet {
  display: block;
  margin-top: var(--space-1);
  font-size: var(--text-meta);
}
</style>
