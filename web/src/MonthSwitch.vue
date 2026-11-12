<script setup lang="ts">
import { formatMonth } from "@/dates";
import { locale, t } from "@/i18n";
import { useMonth } from "@/month";
import UiButton from "@/ui/UiButton.vue";

const { month, shift } = useMonth();
</script>

<template>
  <div class="month">
    <UiButton variant="quiet" :aria-label="t('period.previous')" @click="shift(-1)">‹</UiButton>
    <span class="label">{{ formatMonth(month, locale) }}</span>
    <UiButton variant="quiet" :aria-label="t('period.next')" @click="shift(1)">›</UiButton>
  </div>
</template>

<style scoped>
.month {
  display: flex;
  align-items: center;
}
.month :deep(button) {
  font-size: var(--text-lg);
}
.label {
  min-width: 120px;
  text-align: center;
  font-weight: 500;
}
</style>
