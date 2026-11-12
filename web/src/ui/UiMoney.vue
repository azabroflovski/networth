<script setup lang="ts">
import { computed } from "vue";
import { locale } from "@/i18n";
import { formatAmountParts } from "@/money";

const props = withDefaults(
  defineProps<{
    value: string;
    currency: string;
    exponent?: number;
    signed?: boolean;
    hideCode?: boolean;
  }>(),
  { exponent: 2 },
);

const parts = computed(() =>
  formatAmountParts(props.value, props.exponent, locale.value, props.currency),
);
const plus = computed(
  () => props.signed && !props.value.startsWith("-") && /[1-9]/.test(props.value),
);
</script>

<template>
  <span class="money num">
    <span>{{ plus ? "+" : "" }}{{ parts.whole }}</span>
    <span class="fraction">{{ parts.fraction }}</span>
    <span v-if="!hideCode" class="currency">{{ currency }}</span>
  </span>
</template>

<style scoped>
.fraction {
  opacity: 0.5;
}
.currency {
  margin-left: 0.3em;
  color: var(--muted);
  font-size: 0.85em;
  font-weight: 400;
}
</style>
