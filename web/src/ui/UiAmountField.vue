<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { locale, t } from "@/lib/i18n";
import { caretAfter, formatInput, groupTyped, keptBefore, parseAmount } from "@/lib/money";

// With a currency the number is written as that currency's, and its code
// stays in the field after it, unless `code` is false (as UiMoney's: where
// the currency goes without saying).
// large: the amount a form is about, set bigger than the fields around it.
// figure: that amount as the form's figure, bare: large, read from the left,
// the code right after it.
// inline: the field a value edited in place opens into, in the value's own
// box (--inline-pad-*), so the row keeps still. `prefix`: the sign the shown
// figure has ("−" of an expense), kept before the number while it is typed.
const props = withDefaults(
  defineProps<{
    exponent: number;
    currency?: string;
    code?: boolean;
    invalid?: boolean;
    large?: boolean;
    figure?: boolean;
    inline?: boolean;
    prefix?: string;
  }>(),
  { code: true },
);
const shownCode = computed(() => (props.code ? props.currency : undefined));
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

// The figure is one value, typed over whole: focus selects it (after the
// click that focused it, which would put the caret back).
function onFocus(event: FocusEvent) {
  touched.value = false;
  if (!props.figure) return;
  const input = event.target as HTMLInputElement;
  requestAnimationFrame(() => input.select());
}

function onBlur() {
  touched.value = true;
  if (result.value.ok) text.value = format(result.value.value);
}
</script>

<template>
  <span class="group" :class="{ suffixed: shownCode || prefix, inline, figure }">
    <span v-if="prefix" class="prefix" aria-hidden="true" @mousedown.prevent="field?.focus()">{{
      prefix
    }}</span>
    <input
      ref="field"
      v-bind="$attrs"
      :value="text"
      class="amount num"
      :class="{ large, inline, figure }"
      inputmode="decimal"
      autocomplete="off"
      :aria-invalid="error || invalid ? true : undefined"
      :title="error ? t(`amount.${error}`, { exponent }) : undefined"
      @input="onInput"
      @keydown="onKeydown"
      @focus="onFocus"
      @blur="onBlur"
    />
    <span v-if="shownCode" class="suffix" aria-hidden="true" @mousedown.prevent="field?.focus()">{{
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
  border: 1px solid transparent;
  border-radius: var(--radius);
  background: var(--field);
}
.group.suffixed:hover {
  background: var(--field-hover);
}
.group.suffixed:focus-within {
  background: var(--field-focus);
  outline: var(--ring-width) solid var(--ring);
  outline-offset: var(--ring-offset);
}
/* Fill and ring are the group's: the number inside has none of its own,
   hovered or typed in. */
.suffixed .amount:hover,
.suffixed .amount:focus {
  background: none;
  outline: none;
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
  padding: var(--field-pad-top, 0) var(--space-2) 0 var(--space-1);
  color: var(--muted);
  font-size: var(--text-sm);
  cursor: text;
}
.amount {
  width: 100%;
  min-width: 0;
  height: var(--control-h);
  padding: var(--field-pad-top, 0) var(--field-pad-x) 0;
  border: 1px solid transparent;
  border-radius: var(--radius);
  background: var(--field);
  text-align: right;
}
.amount:hover {
  background: var(--field-hover);
}
.amount:focus {
  background: var(--field-focus);
  outline: var(--ring-width) solid var(--ring);
  outline-offset: var(--ring-offset);
}
.amount[aria-invalid] {
  border-color: var(--danger);
}
.amount::placeholder {
  color: var(--muted);
}
/* In place: the value's box. With the currency, the group is that box. */
.group.suffixed.inline {
  max-width: calc(100% + 2 * var(--inline-pad-x));
  height: auto;
  margin: calc(-1 * var(--inline-pad-y)) calc(-1 * var(--inline-pad-x));
}
.suffixed.inline .amount {
  field-sizing: content;
  min-width: var(--inline-min-w);
  height: auto;
  padding: var(--inline-pad-y) 0 var(--inline-pad-y) var(--inline-pad-x);
  font: inherit;
  line-height: inherit;
}
.suffixed.inline .suffix {
  padding-right: var(--inline-pad-x);
}
.suffixed.inline .prefix {
  padding-left: var(--inline-pad-x);
}
.suffixed.inline .prefix + .amount {
  padding-left: 0;
}
.suffixed.inline .amount:last-child {
  padding-right: var(--inline-pad-x);
}
.group:not(.suffixed) .amount.inline {
  height: auto;
  margin: calc(-1 * var(--inline-pad-y)) calc(-1 * var(--inline-pad-x));
  padding: var(--inline-pad-y) var(--inline-pad-x);
  width: auto;
  field-sizing: content;
  min-width: var(--inline-min-w);
  max-width: calc(100% + 2 * var(--inline-pad-x));
  font: inherit;
  line-height: inherit;
}
/* In place it is drawn as the figure it replaces: no frame or ring, the
   soft fill the figure has under the pointer, only the caret tells. */
.group.suffixed.inline,
.group.suffixed.inline:hover,
.group.suffixed.inline:focus-within,
.group:not(.suffixed) .amount.inline,
.group:not(.suffixed) .amount.inline:hover,
.group:not(.suffixed) .amount.inline:focus {
  background: var(--inline-edit);
  box-shadow: var(--inline-hover-frame);
  outline: none;
}
.amount.large {
  font-size: var(--text-lg);
  font-weight: 600;
}
.group.figure,
.group.figure:hover,
.group.figure:focus-within,
.amount.figure,
.amount.figure:hover,
.amount.figure:focus {
  height: auto;
  background: none;
  outline: none;
}
.amount.figure {
  flex: 0 1 auto;
  width: auto;
  field-sizing: content;
  min-width: 1ch;
  padding: 0;
  font-size: var(--text-xl);
  font-weight: 600;
  letter-spacing: var(--tracking-tight);
  text-align: left;
}
.figure .suffix {
  padding-left: var(--space-2);
  font-size: var(--text-lg);
}
</style>
