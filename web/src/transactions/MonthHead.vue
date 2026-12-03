<script setup lang="ts">
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from "reka-ui";
import type { Range } from "@/workspace/transactionList";
import MonthTotals from "./MonthTotals.vue";
import { monthName } from "./months";

// A month in the feed: a faint line with its name on it, as quiet as a day's
// label, so the list reads on as one. What the month came to, with the
// filters set, is a card on the name, by a click, as the "≈" explanation; loaded when
// it opens. It sticks to
// the top while its month is read, the next one pushing it away.
defineProps<{ month: string; filters: Range }>();
</script>

<template>
  <header class="month" :data-month="month">
    <h2 class="name">
      <PopoverRoot>
        <PopoverTrigger class="trigger">
          {{ monthName(month) }}
        </PopoverTrigger>
        <PopoverPortal>
          <PopoverContent class="month-card" side="bottom" :side-offset="6">
            <MonthTotals :month="month" :filters="filters" />
          </PopoverContent>
        </PopoverPortal>
      </PopoverRoot>
    </h2>
  </header>
</template>

<style scoped>
.month {
  position: sticky;
  top: 0;
  z-index: 2;
  display: flex;
  flex-direction: column;
  align-items: center;
  margin: var(--space-6) calc(-1 * var(--row-pad-x)) 0;
  padding: var(--space-1) var(--row-pad-x);
  background: var(--bg);
}
.month:first-child {
  margin-top: 0;
}
/* Under the page's top bar, when there is one. */
@media (max-width: 899px) {
  .month {
    top: 48px;
  }
}
.name {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  align-self: stretch;
  margin: 0;
  color: var(--muted);
  font-size: var(--text-meta);
  font-weight: 500;
}
.name::before,
.name::after {
  content: "";
  flex: 1;
  height: 1px;
  background: var(--rule-soft);
}
.trigger {
  padding: 2px var(--space-2);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.trigger:hover,
.trigger[data-state="open"] {
  background: var(--tile);
  color: var(--fg);
}
</style>

<style>
/* Over the page, in a portal: not scoped. */
.month-card {
  z-index: 30;
  display: flex;
  flex-direction: column;
  max-width: 360px;
  padding: var(--space-3);
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  font-size: var(--text);
  box-shadow: var(--surface-shadow);
}
</style>
