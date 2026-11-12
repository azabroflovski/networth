<script setup lang="ts">
import { computed } from "vue";
import MonthSwitch from "@/MonthSwitch.vue";
import { t } from "@/i18n";
import { useMonth } from "@/month";
import OperationEntry from "@/operations/OperationEntry.vue";
import OperationList from "@/operations/OperationList.vue";
import { store } from "@/sample";
import UiPageHeader from "@/ui/UiPageHeader.vue";

const { month } = useMonth();
const transactions = computed(() =>
  store.transactions.filter((tx) => tx.occurred_on.startsWith(month.value)),
);
</script>

<template>
  <UiPageHeader>
    {{ t("nav.operations") }}
    <template #actions><MonthSwitch /></template>
  </UiPageHeader>
  <OperationEntry />
  <OperationList :transactions="transactions" />
</template>
