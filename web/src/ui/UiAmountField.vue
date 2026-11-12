<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { locale, t } from "@/i18n";
import { formatAmount, parseAmount } from "@/money";

const props = defineProps<{ exponent: number; currency?: string; invalid?: boolean }>();
const model = defineModel<string | null>({ default: null });

const text = ref(model.value === null ? "" : format(model.value));
const touched = ref(false);
const result = computed(() => parseAmount(text.value, props.exponent));
const error = computed(() =>
  touched.value && !result.value.ok && result.value.error !== "empty" ? result.value.error : null,
);

watch(result, (r) => (model.value = r.ok ? r.value : null));
watch(model, (value) => {
  if (value === null) text.value = "";
  else if (!result.value.ok || result.value.value !== value) text.value = format(value);
});

function format(value: string) {
  return formatAmount(value, props.exponent, locale.value, props.currency);
}

function onBlur() {
  touched.value = true;
  if (result.value.ok) text.value = format(result.value.value);
}
</script>

<template>
  <input
    v-model="text"
    class="amount num"
    inputmode="decimal"
    autocomplete="off"
    :aria-invalid="error || invalid ? true : undefined"
    :title="error ? t(`amount.${error}`, { exponent }) : undefined"
    @focus="touched = false"
    @blur="onBlur"
  />
</template>

<style scoped>
.amount {
  width: 100%;
  min-width: 0;
  height: var(--control-h);
  padding: 0 var(--space-2);
  border: 1px solid var(--rule);
  border-radius: var(--radius);
  background: var(--bg);
  text-align: right;
}
.amount:hover {
  border-color: var(--rule-strong);
}
.amount:focus {
  border-color: var(--accent);
  outline: none;
}
.amount[aria-invalid] {
  border-color: var(--danger);
}
.amount::placeholder {
  color: var(--muted);
}
</style>
