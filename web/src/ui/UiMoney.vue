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
    <!-- A real space, not a margin: copied, the amount reads "730 000 UZS". -->
    <span v-if="!hideCode" class="currency">&nbsp;{{ currency }}</span>
  </span>
</template>

<style scoped>
.fraction {
  opacity: 0.5;
}
.currency {
  color: var(--muted);
  font-size: 0.85em;
  font-weight: 400;
}
</style>
