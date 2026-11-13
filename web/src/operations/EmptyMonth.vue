<script setup lang="ts">
import { PhArrowRight } from "@phosphor-icons/vue";
import { ref, watch } from "vue";
import { latestBefore } from "@/data";
import { formatDay, monthRange } from "@/dates";
import { locale, t } from "@/i18n";
import { usePeriod } from "@/period";

// An empty period says where the history continues: the balance may come
// from an operation months ago, e.g. the opening balance.
const props = defineProps<{ accountId?: string }>();

const { period, set } = usePeriod();
const latest = ref<string | null>(null);

watch(
  [period, () => props.accountId],
  async () => {
    latest.value = null;
    if (!period.value) return;
    const tx = await latestBefore(period.value.from, props.accountId).catch(() => null);
    latest.value = tx?.occurred_on ?? null;
  },
  { immediate: true },
);
</script>

<template>
  <p class="empty-month">
    {{ t("list.empty") }}
    <button v-if="latest" type="button" @click="set(monthRange(latest.slice(0, 7)))">
      {{ t("list.latest", { date: formatDay(latest, locale) }) }} <PhArrowRight :size="12" />
    </button>
  </p>
</template>

<style scoped>
.empty-month {
  margin: 0;
  color: var(--muted);
}
.empty-month button {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  margin-left: var(--space-1);
  color: var(--fg);
  text-decoration: none;
}
.empty-month button:hover {
  text-decoration: underline;
}
</style>
