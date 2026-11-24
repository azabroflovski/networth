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
// the currency. `balance`: on an account, the name of the balance column,
// said over the first day only (empty elsewhere, keeping the columns).
const props = defineProps<{
  date: string;
  currency?: string;
  spent: Money[];
  estimate: Total | null;
  balance?: string;
}>();

const { set: setPeriod } = usePeriod();

function label() {
  const text = formatDay(props.date, locale.value);
  if (props.date === localDate()) return t("date.today", { date: text });
  if (props.date === shiftDays(localDate(), -1)) return t("date.yesterday", { date: text });
  return text;
}
</script>

<template>
  <div class="day-head" :class="{ 'with-balance': balance !== undefined }">
    <span v-if="currency">{{ currency }}</span>
    <button
      v-else
      type="button"
      class="day-link"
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
    <span v-if="balance !== undefined" class="day-balance">{{ balance }}</span>
  </div>
</template>

<style scoped>
/* Days are the only headings, as in the journal: no row of column titles
   competes with them. A day is underlined, inset like the rows: it parts
   days, air parts rows. It stays at the top while its day is in view. */
.day-head {
  position: sticky;
  top: 0;
  z-index: 1;
  display: flex;
  justify-content: space-between;
  margin-inline: calc(-1 * var(--row-pad-x));
  padding: var(--space-2) var(--row-pad-x);
  background: var(--bg);
  /* Stuck, the row scrolling under it is cut a little below the line. */
  box-shadow: 0 3px 0 var(--bg);
  color: var(--muted);
  font-size: var(--text-sm);
}
.day-head::after {
  content: "";
  position: absolute;
  right: var(--row-pad-x);
  bottom: 0;
  left: var(--row-pad-x);
  height: 1px;
  background: var(--rule);
}
.day-link {
  padding: 0;
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.day-link:hover {
  color: var(--fg);
  text-decoration: underline;
}
.day-spent {
  display: flex;
  gap: var(--space-3);
}
/* On an account the heading names the balance column, above it. */
.with-balance {
  display: grid;
  grid-template-columns: var(--cols);
  gap: 0 var(--space-3);
}
.with-balance > :first-child {
  grid-column: 1 / 3;
  justify-self: start;
}
.with-balance .day-spent {
  justify-content: flex-end;
}
.day-balance {
  text-align: right;
}
/* Under the page's top bar, when there is one. */
@media (max-width: 899px) {
  .day-head {
    top: 48px;
  }
}
@container (max-width: 640px) {
  .day-head,
  .with-balance {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-1) var(--space-3);
  }
}
</style>
