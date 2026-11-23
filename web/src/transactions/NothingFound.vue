<script setup lang="ts">
import { t } from "@/lib/i18n";
import UiEmpty from "@/ui/UiEmpty.vue";

// Nothing in the period: in a month, the way on is to look through all time.
defineProps<{ allTime: boolean }>();
const emit = defineEmits<{ allTime: [] }>();
</script>

<template>
  <UiEmpty
    line
    :title="allTime ? t('filter.nothing') : t('filter.nothing_month')"
    :action="allTime ? undefined : t('filter.search_all_time')"
    @action="emit('allTime')"
  />
</template>
