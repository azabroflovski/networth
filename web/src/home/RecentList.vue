<script setup lang="ts">
import { computed } from "vue";
import { dayText } from "@/lib/i18n/days";
import type { Transaction } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import { mainCurrency } from "@/rates/choice";
import { categoryName } from "@/transactions/options";
import { toRow } from "@/transactions/rows";
import UiMoney from "@/ui/UiMoney.vue";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import UiSection from "@/ui/UiSection.vue";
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
  <UiSection v-if="latest.length" :title="t('home.latest')" :to="{ name: 'transactions' }">
    <UiList>
      <UiListItem
        v-for="row in latest"
        :key="row.id"
        :to="{ name: 'transactions', query: { op: row.id } }"
        :title="row.label"
        :meta="row.hint"
        :fresh="row.fresh"
      >
        <UiMoney
          format="full"
          :value="row.money.amount"
          :currency="row.money.currency"
          :sign="row.signed ? 'always' : 'auto'"
          :code="row.money.currency !== mainCurrency"
        />
      </UiListItem>
    </UiList>
  </UiSection>
</template>
