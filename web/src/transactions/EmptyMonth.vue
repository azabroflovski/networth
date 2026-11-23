<script setup lang="ts">
import { ref, watch } from "vue";
import { latest } from "@/workspace/transactionList";
import { formatDay, monthRange } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { usePeriod } from "@/period/period";
import UiEmpty from "@/ui/UiEmpty.vue";

// An empty period says where the history is: the latest operation before it,
// or else the latest of all.
const props = defineProps<{ accountId?: string; title?: string }>();

const { period, set } = usePeriod();
const nearest = ref<string | null>(null);

watch(
  [period, () => props.accountId],
  async () => {
    nearest.value = null;
    if (!period.value) return;
    try {
      const tx =
        (await latest({ before: period.value.from, accountId: props.accountId })) ??
        (await latest({ accountId: props.accountId }));
      nearest.value = tx?.occurred_on ?? null;
    } catch {
      nearest.value = null;
    }
  },
  { immediate: true },
);
</script>

<template>
  <UiEmpty
    line
    :title="title ?? t('list.empty')"
    :action="nearest ? t('list.latest', { date: formatDay(nearest, locale) }) : undefined"
    @action="nearest && set(monthRange(nearest.slice(0, 7)))"
  />
</template>
