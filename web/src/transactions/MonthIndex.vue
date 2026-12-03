<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { failedToLoad } from "@/app/notice";
import { session } from "@/app/session";
import { localDate, shiftMonth } from "@/lib/dates";
import { t } from "@/lib/i18n";
import { netWorthHistory } from "@/workspace/reports";
import { store } from "@/workspace/store";
import { loadMoreTransactions } from "@/workspace/transactionList";
import { monthName, useShownMonth } from "./months";

// The feed's contents, quietly beside it on a wide screen: the months from
// now back to where history begins, the year said where it turns, the month
// on screen marked. A month goes to its place in the feed, loading the feed
// on to it first (with filters a month may have nothing: the next one
// before it, then). Not a filter: the feed stays whole. It shows once the
// feed is being read (its first month at the top), not over the page's
// tools.
const thisMonth = localDate().slice(0, 7);
const firstMonth = ref<string | null>(null);
watch(
  () => session.workspaceId,
  async () => {
    const history = await netWorthHistory(localDate(), 1).catch(() => null);
    firstMonth.value = history?.started_on?.slice(0, 7) ?? null;
  },
  { immediate: true },
);

const months = computed(() => {
  const out: string[] = [];
  const first = firstMonth.value ?? shiftMonth(thisMonth, -11);
  for (let m = thisMonth; m >= first && out.length < 240; m = shiftMonth(m, -1)) out.push(m);
  return out;
});

// The month on screen; shown once the feed is read (a month's heading stuck).
const first = () => store.transactions[0]?.occurred_on.slice(0, 7);
const { current, reading } = useShownMonth(first);

// The heading of `month`, or of the nearest month before it that has one.
const headOf = (month: string) =>
  [...document.querySelectorAll<HTMLElement>(".month[data-month]")].find(
    (h) => (h.dataset.month ?? "") <= month,
  );
const loadedPast = (month: string) =>
  store.transactions.some((tx) => tx.occurred_on.slice(0, 7) < month);

const going = ref(false);
async function go(month: string) {
  if (going.value) return;
  going.value = true;
  try {
    while (!loadedPast(month) && store.nextCursor) await loadMoreTransactions();
    await new Promise(requestAnimationFrame);
    headOf(month)?.scrollIntoView({ block: "start" });
    current.value = month;
  } catch (e) {
    failedToLoad(e);
  } finally {
    going.value = false;
  }
}
</script>

<template>
  <nav v-show="reading" class="index" :aria-label="t('feed.months')">
    <template v-for="(m, i) in months" :key="m">
      <span v-if="i > 0 && m.slice(5) === '12'" class="year">{{ m.slice(0, 4) }}</span>
      <button type="button" :class="{ current: m === current }" @click="go(m)">
        {{ monthName(m, false) }}
      </button>
    </template>
  </nav>
</template>

<style scoped>
.index {
  position: sticky;
  top: var(--space-5);
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  max-height: calc(100vh - 2 * var(--space-5));
  overflow-y: auto;
  scrollbar-width: none;
}
.index::-webkit-scrollbar {
  display: none;
}
button {
  padding: 3px var(--space-2);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  font: inherit;
  font-size: var(--text-meta);
  text-align: left;
  cursor: pointer;
}
button:hover {
  color: var(--fg);
}
button.current {
  background: var(--tile);
  color: var(--fg);
  font-weight: 500;
}
.year {
  margin: var(--space-3) 0 var(--space-1);
  padding: 0 var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 600;
}
</style>
