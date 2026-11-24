<script setup lang="ts">
import { computed } from "vue";
import { type MoneyFormat } from "@/lib/money";
import { moneyExact, moneyParts } from "@/lib/money/show";

// An amount in the user's format ("57,2 млн UZS"), or as `format` says where
// the exact one is the point (an operation, a field); a shortened one tells
// the exact amount on hover. The fraction is quieter, the code smaller.
const props = withDefaults(
  defineProps<{
    value: string;
    currency: string;
    format?: MoneyFormat;
    sign?: "auto" | "always" | "never";
    code?: boolean;
    approx?: boolean;
    // An estimate (in a currency by the rates): no zero fraction.
    whole?: boolean;
  }>(),
  { code: true },
);

const options = computed(() => ({
  format: props.format,
  sign: props.sign,
  code: props.code,
  approx: props.approx,
  whole: props.whole,
}));
const parts = computed(() => moneyParts(props.value, props.currency, options.value));
const full = computed(() => ({ ...options.value, format: "full" as const }));
const shortened = computed(
  () => parts.value.number !== moneyParts(props.value, props.currency, full.value).number,
);
const exact = computed(() =>
  moneyExact(props.value, props.currency, { ...full.value, code: true }),
);
</script>

<template>
  <span v-tip="shortened ? exact : ''" class="money num">
    <span>{{ parts.prefix }}{{ parts.number }}</span>
    <span class="fraction">{{ parts.fraction }}</span>
    <!-- A real space, not a margin: copied, the amount reads "730 000 UZS". -->
    <span v-if="parts.code" class="currency">&nbsp;{{ parts.code }}</span>
  </span>
</template>

<style scoped>
.fraction {
  opacity: 0.5;
}
.currency {
  color: var(--muted);
  font-size: 0.75em;
  font-weight: 400;
}
</style>
