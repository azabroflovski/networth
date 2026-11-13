<script setup lang="ts">
import { PhArrowRight } from "@phosphor-icons/vue";
import { t } from "@/i18n";

// Nothing in the period: in a month, the way on is to look through all time.
defineProps<{ allTime: boolean }>();
const emit = defineEmits<{ allTime: [] }>();
</script>

<template>
  <p class="nothing">
    {{ allTime ? t("filter.nothing") : t("filter.nothing_month") }}
    <button v-if="!allTime" type="button" @click="emit('allTime')">
      {{ t("filter.search_all_time") }} <PhArrowRight :size="12" />
    </button>
  </p>
</template>

<style scoped>
.nothing {
  margin: 0;
  color: var(--muted);
}
button {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  margin-left: var(--space-1);
  padding: 0;
  border: 0;
  background: none;
  color: var(--fg);
  font: inherit;
  cursor: pointer;
}
button:hover {
  text-decoration: underline;
}
</style>
