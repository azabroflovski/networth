<script setup lang="ts">
import { computed } from "vue";
import { localDate } from "@/lib/dates";
import { t } from "@/lib/i18n";
import { money } from "@/lib/money/show";
import { payableNow } from "@/recurring/due";
import DueList from "@/recurring/DueList.vue";
import { soonSpent } from "@/recurring/soon";
import { recurringTitle } from "@/recurring/targets";
import UiSection from "@/ui/UiSection.vue";
import { store } from "@/workspace/store";

// The payments, as the home page's other blocks: the list holds what waits
// to be paid, what to do now (the amount after the name, its day in red once
// past, a way to pay it at the row's end); under it, what goes out this week
// said as a sentence naming the payments. None of either: no section.
const SHOWN = 4;
const today = localDate();
const due = computed(() => payableNow());
const week = computed(() => soonSpent(store.due, today));
const rest = computed(() => Math.max(0, due.value.length - SHOWN));

// "На неделе спишется ещё 3 млн UZS и 14,99 USD: Аренда, YouTube Premium":
// the week's expenses by currency ("ещё" when some already wait), then
// their names, three at most.
const NAMED = 3;
const weekSum = computed(() => {
  const { totals } = week.value;
  if (!totals.length) return t("home.week_due");
  const amount = totals.map((m) => money(m.amount, m.currency)).join(` ${t("recurring.and")} `);
  return t(due.value.length ? "home.week_out_more" : "home.week_out", { amount });
});
const weekNames = computed(() => {
  const all = [...new Set(week.value.items.map((d) => recurringTitle(d.recurring)))];
  const named = all.slice(0, NAMED).join(", ");
  return all.length > NAMED
    ? `${named} ${t("recurring.and")} ${t("due.more", { n: all.length - NAMED })}`
    : named;
});
</script>

<template>
  <UiSection
    v-if="due.length || week.items.length"
    :title="t('nav.recurring')"
    :to="{ name: 'recurring' }"
  >
    <DueList v-if="due.length" :due="due.slice(0, SHOWN)" />
    <RouterLink v-if="rest" :to="{ name: 'recurring' }" class="more">
      {{ t("due.more", { n: rest }) }}
    </RouterLink>
    <template v-if="week.items.length" #note>
      {{ weekSum }}
      <RouterLink :to="{ name: 'recurring' }" class="week-names">{{ weekNames }}</RouterLink>
    </template>
  </UiSection>
</template>

<style scoped>
.more {
  display: inline-block;
  margin-top: var(--space-2);
  color: var(--muted);
  font-size: var(--text);
  text-decoration: none;
}
.more:hover {
  color: var(--fg);
}
.week-names {
  color: inherit;
}
.week-names:hover {
  color: var(--fg);
}
</style>
