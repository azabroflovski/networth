<script setup lang="ts">
import { computed } from "vue";
import { dayText } from "@/composer/describe";
import type { Transaction } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import { mainCurrency } from "@/rates/choice";
import { categoryName } from "@/transactions/options";
import { toRow } from "@/transactions/rows";
import UiMoney from "@/ui/UiMoney.vue";
import { store } from "@/workspace/store";

const props = defineProps<{ recent: Transaction[] }>();

// The latest few operations, quietly: what, when and where, how much; the
// one just written is marked for a moment.
const latest = computed(() =>
  props.recent.slice(0, 4).map((tx) => {
    const row = toRow(tx);
    const categories = row.categoryIds.map(categoryName).filter(Boolean).join(", ");
    return {
      id: tx.id,
      label: row.description ?? (categories || t(`type.${row.type}`)),
      hint: [dayText(row.date), row.account].filter(Boolean).join(" · "),
      money: row.money,
      signed: row.signed,
      fresh: store.fresh.includes(tx.id),
    };
  }),
);
</script>

<template>
  <section v-if="latest.length" class="latest">
    <div class="latest-head">
      <h2 class="latest-title">{{ t("home.latest") }}</h2>
      <RouterLink :to="{ name: 'transactions' }" class="latest-all">
        {{ t("nav.all_transactions") }} →
      </RouterLink>
    </div>
    <RouterLink
      v-for="row in latest"
      :key="row.id"
      :to="{ name: 'transactions', query: { op: row.id } }"
      class="latest-row"
      :class="{ fresh: row.fresh }"
    >
      <span class="latest-what">
        <span class="latest-label">{{ row.label }}</span>
        <span class="latest-hint">{{ row.hint }}</span>
      </span>
      <UiMoney
        format="full"
        :value="row.money.amount"
        :currency="row.money.currency"
        :sign="row.signed ? 'always' : 'auto'"
        :code="row.money.currency !== mainCurrency"
      />
    </RouterLink>
  </section>
</template>

<style scoped>
/* The latest operations: rows with no lines between them, rounded like the
   field, lit on hover; their text on the page's edge, as in the tables. */
.latest {
  display: flex;
  flex-direction: column;
  margin-top: var(--space-4);
}
.latest-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: var(--space-1);
}
.latest-title {
  margin: 0;
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: normal;
}
.latest-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  margin-inline: calc(-1 * var(--row-pad-x));
  padding: var(--space-2) var(--row-pad-x);
  border-radius: var(--radius-lg);
  color: inherit;
  text-decoration: none;
}
.latest-row:hover,
.latest-row.fresh {
  background: var(--hover);
}
.latest-what {
  display: flex;
  flex-direction: column;
  min-width: 0;
}
.latest-label,
.latest-hint {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.latest-hint {
  color: var(--secondary);
  font-size: var(--text-meta);
}
.latest-all {
  margin-right: calc(-1 * var(--space-2));
  padding: var(--space-1) var(--space-2);
  border-radius: var(--radius);
  color: var(--muted);
  font-size: var(--text-sm);
  text-decoration: none;
}
.latest-all:hover {
  background: var(--hover);
  color: var(--fg);
}
</style>
