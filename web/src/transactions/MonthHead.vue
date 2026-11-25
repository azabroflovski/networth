<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref } from "vue";
import { monthRange } from "@/lib/dates";
import type { Range } from "@/workspace/transactionList";
import FoundTotals from "./FoundTotals.vue";
import { monthName } from "./months";

// A month in the operations' feed: its name and what it came to in one
// line, summed by the server over the whole month with the filters set
// ("35 операций · потрачено … · пришло …"). It sticks to the top while its
// month is read, the next one pushing it away: it says where one is. Only
// says: going elsewhere is scrolling. Stuck, a faint line under it.
defineProps<{ month: string; filters: Range }>();

// Stuck when the top edge of the heading is held by the page's top.
const head = ref<HTMLElement>();
const stuck = ref(false);
let observer: IntersectionObserver | undefined;
onMounted(() => {
  const top = matchMedia("(max-width: 899px)").matches ? 49 : 1;
  observer = new IntersectionObserver(
    ([entry]) =>
      (stuck.value =
        !!entry && entry.intersectionRatio < 1 && entry.boundingClientRect.top < top + 1),
    { threshold: 1, rootMargin: `-${top}px 0px 0px 0px` },
  );
  if (head.value) observer.observe(head.value);
});
onBeforeUnmount(() => observer?.disconnect());
</script>

<template>
  <header ref="head" class="month" :class="{ stuck }" :data-month="month">
    <h2 class="name">{{ monthName(month) }}</h2>
    <FoundTotals plain :query="{ ...filters, ...monthRange(month) }" />
  </header>
</template>

<style scoped>
.month {
  position: sticky;
  top: 0;
  z-index: 2;
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: var(--space-1);
  margin: calc(var(--space-6) + var(--space-2)) calc(-1 * var(--row-pad-x)) 0;
  padding: var(--space-2) var(--row-pad-x);
  background: var(--bg);
}
.month:first-child {
  margin-top: 0;
}
.month.stuck {
  box-shadow: 0 1px 0 var(--rule-soft);
}
/* Under the page's top bar, when there is one. */
@media (max-width: 899px) {
  .month {
    top: 48px;
  }
}
.name {
  margin: 0;
  font-size: calc(var(--text-lg) * 1.25);
  font-weight: 600;
  letter-spacing: var(--tracking-tight);
}
</style>
