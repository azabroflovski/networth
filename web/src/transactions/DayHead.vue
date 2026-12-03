<script setup lang="ts">
import type { Total } from "@/lib/api/types";
import { formatDay, localDate, shiftDays } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { usePeriod } from "@/period/period";
import Estimate from "@/rates/Estimate.vue";
import UiMoney from "@/ui/UiMoney.vue";
import type { Money } from "./rows";

// The heading of a day in the list: the day (a way to show it alone), what
// was spent on it, always with its currency (days next to each other read
// alike), estimated in the base currency when spent in several.
// Sorted by amount, the list is grouped by currency instead: the heading is
// the currency.
const props = defineProps<{
  date: string;
  currency?: string;
  spent: Money[];
  estimate: Total | null;
  // Under its month's heading (the feed): the year is said there.
  inMonth?: boolean;
}>();

const { set: setPeriod } = usePeriod();

function label() {
  const [y = 0, m = 1, d = 1] = props.date.split("-").map(Number);
  const text = props.inMonth
    ? new Intl.DateTimeFormat(locale.value, { day: "numeric", month: "long" }).format(
        new Date(y, m - 1, d),
      )
    : formatDay(props.date, locale.value);
  if (props.date === localDate()) return t("date.today", { date: text });
  if (props.date === shiftDays(localDate(), -1)) return t("date.yesterday", { date: text });
  return text;
}
</script>

<template>
  <div class="day-head">
    <span v-if="currency">{{ currency }}</span>
    <button
      v-else
      type="button"
      class="day-link ui-action ui-quiet-line"
      v-tip="t('period.show_day')"
      @click="setPeriod({ from: date, to: date })"
    >
      {{ label() }}
    </button>
    <span v-if="!currency" class="day-spent">
      <Estimate v-if="estimate" :total="estimate" :on="date" />
      <template v-else>
        <UiMoney
          v-for="s in spent"
          :key="s.currency"
          :value="s.amount"
          :currency="s.currency"
          code
        />
      </template>
    </span>
  </div>
</template>

<style scoped>
/* Days head their rows, as in the journal: no row of column titles
   competes with them. A day is a quiet bold label with air above it, under
   the month's larger heading in a feed; no line: air parts days and rows.
   It does not stick: the month's heading does. */
.day-head {
  display: flex;
  justify-content: space-between;
  margin-inline: calc(-1 * var(--row-pad-x));
  align-items: baseline;
  padding: var(--space-5) var(--row-pad-x) var(--space-2);
  color: var(--secondary);
  font-size: var(--text);
  font-weight: 600;
}
.day-link {
  padding: 0;
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.day-spent {
  color: var(--muted);
  font-size: var(--text-meta);
  font-weight: 400;
}
.day-spent {
  display: flex;
  gap: var(--space-3);
}
@container (max-width: 640px) {
  .day-head {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-1) var(--space-3);
  }
}
</style>
