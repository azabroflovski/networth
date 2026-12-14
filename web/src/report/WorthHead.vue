<script setup lang="ts">
import { computed } from "vue";
import { formatDay, monthRange } from "@/lib/dates";
import { isZero, sumDecimals } from "@/lib/money";
import { locale, sentences, t } from "@/lib/i18n";
import { usePeriod } from "@/period/period";
import { money } from "@/lib/money/show";
import UiCard from "@/ui/UiCard.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiSection from "@/ui/UiSection.vue";
import { store } from "@/workspace/store";
import { ahead, pace } from "./summary";
import TrendChart from "./TrendChart.vue";
import type { ReportState } from "./useReport";
import { capital } from "./words";

// The report's head, the period's outcome, under its title "Нетворс на 30
// ноября", on a grey card: what there is at its end, large; one short line on how it moved
// ("+13,8 млн за ноябрь · быстрее, чем обычно", or, having fallen, where
// most of it went), its last months (a month picked from them), and in the
// current month where the payments still due leave it.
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

const change = computed(() => {
  const w = worth.value;
  if (!w) return null;
  if (isZero(w.change))
    return { text: t("report.worth_same", { when: capital(periodWord.value) }) };
  const amount = money(w.change, shownIn.value, {
    sign: "always",
    code: false,
    whole: estimated.value,
  });
  const p = compare.value
    ? pace(points.value, w.change, exponent.value, compare.value.kind === "days")
    : null;
  // Fell, and one category took most of the spending: say which.
  const top = expenses.value[0];
  const why = p
    ? t(`report.pace_${p}`)
    : w.change.startsWith("-") && top?.id && top.share >= 40
      ? t("report.mostly", { name: top.name })
      : "";
  return {
    text: `${amount} ${periodWord.value}${why ? ` · ${why}` : ""}`,
    down: w.change.startsWith("-"),
    up: !w.change.startsWith("-"),
  };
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
  return sentences(
    t("report.forecast", { day, amount: short(net) }),
    next.unknown ? t("report.no_amount", { count: next.unknown }) : "",
  );
});

const pickMonth = (i: number) => {
  const on = points.value[i]?.on;
  if (on) setPeriod(monthRange(on.slice(0, 7)));
};
</script>

<template>
  <UiSection v-if="worth" :title="t('report.networth', { day: formatDay(range.to, locale) })">
    <UiCard class="worth">
      <UiMoney class="big" :value="worth.net" :currency="shownIn" :approx="estimated" />
      <p v-if="change" class="change" :class="{ up: change.up, down: change.down }">
        {{ change.text }}
      </p>
      <!-- Two points are not a trend yet. The last one is the period's. -->
      <TrendChart
        v-if="points.length > 2"
        class="chart"
        :points="points"
        :currency="shownIn"
        :exponent="exponent"
        :whole="estimated"
        @select="pickMonth"
      />
      <p v-if="comingText" class="coming">{{ comingText }}</p>
    </UiCard>
  </UiSection>
</template>

<style scoped>
.worth {
  display: flex;
  flex-direction: column;
  padding: var(--space-4) var(--space-5) var(--space-3);
}
.big {
  font-size: var(--text-figure);
  font-weight: 600;
  letter-spacing: var(--tracking-tight);
  line-height: 1.2;
}
.change {
  margin: var(--space-1) 0 0;
  color: var(--secondary);
}
.change.up {
  color: var(--income);
}
.change.down {
  color: var(--danger);
}
.chart {
  margin-top: var(--space-4);
}
.coming {
  margin: var(--space-2) 0 0;
  color: var(--muted);
  font-size: var(--text-meta);
}
</style>
