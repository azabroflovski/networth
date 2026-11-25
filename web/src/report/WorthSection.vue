<script setup lang="ts">
import { computed } from "vue";
import { formatDay, monthRange } from "@/lib/dates";
import { isZero, sumDecimals } from "@/lib/money";
import { locale, t } from "@/lib/i18n";
import { usePeriod } from "@/period/period";
import UiCard from "@/ui/UiCard.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiSection from "@/ui/UiSection.vue";
import { store } from "@/workspace/store";
import { ahead, pace } from "./summary";
import TrendChart from "./TrendChart.vue";
import type { ReportState } from "./useReport";
import { capital, sentence } from "./words";

// What there is at the period's end, and how it got there, on one card: the
// net worth, one sentence on how it moved and at what pace (or, having
// fallen, where most of it went), and its last months, a month picked from
// them; in the current month, under it, where the payments still due leave
// it.
const props = defineProps<{ r: ReportState }>();
const {
  compare,
  exponent,
  expenses,
  points,
  periodWord,
  range,
  short,
  shownIn,
  estimated,
  today,
  worth,
} = props.r;
const { set: setPeriod } = usePeriod();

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

const pickMonth = (i: number) => {
  const on = points.value[i]?.on;
  if (on) setPeriod(monthRange(on.slice(0, 7)));
};
</script>

<template>
  <UiSection v-if="worth" :title="t('report.networth', { day: formatDay(range.to, locale) })">
    <UiCard class="card">
      <UiMoney class="big" :value="worth.net" :currency="shownIn" :approx="estimated" />
      <p class="said">{{ worthText }}</p>
      <!-- Two points are not a trend yet. The last one is the period's. -->
      <TrendChart
        v-if="points.length > 2"
        :points="points"
        :currency="shownIn"
        :exponent="exponent"
        :whole="estimated"
        @select="pickMonth"
      />
    </UiCard>
    <template v-if="comingText" #note>{{ comingText }}</template>
  </UiSection>
</template>

<style scoped>
.card {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
  padding: var(--space-4) var(--space-5) var(--space-3);
}
.said {
  margin: 0;
  color: var(--secondary);
  line-height: 1.5;
}
.big {
  font-size: var(--text-figure);
  letter-spacing: var(--tracking-tight);
  font-weight: 600;
}
</style>
