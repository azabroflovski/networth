<script setup lang="ts">
import { computed } from "vue";
import { t } from "@/lib/i18n";
import { money } from "@/lib/money/show";
import { store } from "@/workspace/store";
import { localDate } from "@/lib/dates";
import { payableNow } from "./due";
import { soonSpent } from "./soon";
import { recurringTitle } from "./targets";

// What goes out in the coming week, as one quiet sentence: how much and on
// what, a way to the payments; "ещё" when some are already waiting.
const soon = computed(() => soonSpent(store.due, localDate()));
const names = computed(() => {
  const all = [...new Set(soon.value.items.map((d) => recurringTitle(d.recurring)))];
  const shown = all.slice(0, 3).join(", ");
  return all.length > 3 ? t("recurring.soon_more", { names: shown, n: all.length - 3 }) : shown;
});
const total = computed(() =>
  soon.value.totals.map((m) => money(m.amount, m.currency)).join(` ${t("recurring.and")} `),
);
</script>

<template>
  <p v-if="soon.items.length" class="soon">
    {{
      total
        ? t(payableNow().length ? "recurring.soon_sum_more" : "recurring.soon_sum", {
            amount: total,
          })
        : t("recurring.soon_due")
    }}
    <RouterLink :to="{ name: 'recurring' }" class="soon-names">{{ names }}</RouterLink>
  </p>
</template>

<style scoped>
.soon {
  margin: 0;
  color: var(--secondary);
  font-size: var(--text-meta);
  text-align: center;
}
.soon-names {
  color: inherit;
}
.soon-names:hover {
  color: var(--fg);
}
</style>
