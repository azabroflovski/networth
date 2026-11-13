<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { locale, t } from "@/i18n";
import { caretAfter, formatInput, groupTyped, keptBefore, parseAmount } from "@/money";

// With a currency its code stays in the field, after the number.
const props = defineProps<{
  exponent: number;
  currency?: string;
  invalid?: boolean;
}>();
const model = defineModel<string | null>({ default: null });
defineOptions({ inheritAttrs: false });
const field = ref<HTMLInputElement>();

const text = ref(model.value === null ? "" : format(model.value));
const touched = ref(false);
const result = computed(() => parseAmount(text.value, props.exponent));
const error = computed(() =>
  touched.value && !result.value.ok && result.value.error !== "empty" ? result.value.error : null,
);

watch(result, (r) => (model.value = r.ok ? r.value : null));
// A value cleared from outside (after saving) clears the text; a value that
// is empty because the text is half-typed ("120+") leaves the text alone.
watch(model, (value) => {
  if (value === null) {
    if (result.value.ok) text.value = "";
  } else if (!result.value.ok || result.value.value !== value) text.value = format(value);
});

function format(value: string) {
  return formatInput(value, props.exponent, locale.value, props.currency);
}

// Thousands get their spaces while typing; the caret stays after the same
// digits, so editing in the middle works.
function onInput(event: Event) {
  const input = event.target as HTMLInputElement;
  const kept = keptBefore(input.value, input.selectionStart ?? input.value.length);
  const grouped = groupTyped(input.value);
  text.value = grouped;
  if (grouped === input.value) return;
  input.value = grouped;
  const caret = caretAfter(grouped, kept);
  input.setSelectionRange(caret, caret);
}

// Deleting next to a space deletes the digit beyond it, not the space alone
// (which grouping would put back at once).
function onKeydown(event: KeyboardEvent) {
  const input = event.target as HTMLInputElement;
  const at = input.selectionStart;
  if (at === null || at !== input.selectionEnd) return;
  const space = /[\s\u00a0\u202f]/;
  if (event.key === "Backspace" && at > 0 && space.test(input.value[at - 1]!))
    input.setSelectionRange(at - 1, at - 1);
  if (event.key === "Delete" && space.test(input.value[at] ?? ""))
    input.setSelectionRange(at + 1, at + 1);
}

function onBlur() {
  touched.value = true;
  if (result.value.ok) text.value = format(result.value.value);
}
</script>

<template>
  <span class="group" :class="{ suffixed: currency }">
    <input
      ref="field"
      v-bind="$attrs"
      :value="text"
      class="amount num"
      inputmode="decimal"
      autocomplete="off"
      :aria-invalid="error || invalid ? true : undefined"
      :title="error ? t(`amount.${error}`, { exponent }) : undefined"
      @input="onInput"
      @keydown="onKeydown"
      @focus="touched = false"
      @blur="onBlur"
    />
    <span v-if="currency" class="suffix" aria-hidden="true" @mousedown.prevent="field?.focus()">{{
      currency
    }}</span>
  </span>
</template>

<style scoped>
.group {
  display: contents;
}
/* With the currency the frame is the group's: the number and the code sit
   side by side in it, a small gap apart. */
.group.suffixed {
  display: flex;
  align-items: center;
  min-width: 0;
  height: var(--control-h);
  border: 1px solid var(--rule);
  border-radius: var(--radius);
  background: var(--bg);
}
.group.suffixed:hover {
  border-color: var(--rule-strong);
}
.group.suffixed:focus-within {
  border-color: var(--accent);
}
.group.suffixed:has(.amount[aria-invalid]) {
  border-color: var(--danger);
}
.suffixed .amount {
  flex: 1;
  height: 100%;
  padding-right: 0;
  border: 0;
  background: none;
}
.suffix {
  padding: 0 var(--space-2) 0 var(--space-1);
  color: var(--muted);
  font-size: var(--text-sm);
  cursor: text;
}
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
