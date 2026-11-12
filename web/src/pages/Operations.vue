<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref } from "vue";
import MonthSwitch from "@/MonthSwitch.vue";
import { t } from "@/i18n";
import { useMonth } from "@/month";
import OperationEntry from "@/operations/OperationEntry.vue";
import OperationList from "@/operations/OperationList.vue";
import { store } from "@/sample";
import UiPageHeader from "@/ui/UiPageHeader.vue";

const { month } = useMonth();
const entry = ref<InstanceType<typeof OperationEntry>>();
const transactions = computed(() =>
  store.transactions.filter((tx) => tx.occurred_on.startsWith(month.value)),
);

function onKey(event: KeyboardEvent) {
  const target = event.target as HTMLElement;
  if (event.key !== "n" && event.key !== "т") return;
  if (event.metaKey || event.ctrlKey || event.altKey) return;
  if (target.closest("input, textarea, [contenteditable]")) return;
  event.preventDefault();
  entry.value?.focus();
}
onMounted(() => window.addEventListener("keydown", onKey));
onUnmounted(() => window.removeEventListener("keydown", onKey));
</script>

<template>
  <UiPageHeader>
    {{ t("nav.operations") }}
    <template #actions><MonthSwitch /></template>
  </UiPageHeader>
  <OperationEntry ref="entry" />
  <OperationList :transactions="transactions" />
</template>
