<script setup lang="ts">
import { nextTick, ref } from "vue";

const props = defineProps<{
  value: string;
  disabled?: boolean;
  placeholder?: string;
  // An empty value is saved too (clearing a description).
  clearable?: boolean;
  // What the input starts with when the shown value is formatted (an amount).
  editValue?: string;
}>();
const emit = defineEmits<{ save: [value: string] }>();

const editing = ref(false);
const draft = ref("");
const input = ref<HTMLInputElement>();

async function start() {
  if (props.disabled) return;
  draft.value = props.editValue ?? props.value;
  editing.value = true;
  await nextTick();
  input.value?.select();
}

function finish(save: boolean) {
  if (!editing.value) return;
  editing.value = false;
  const value = draft.value.trim();
  const before = props.editValue ?? props.value;
  if (save && (value || props.clearable) && value !== before) emit("save", value);
}
</script>

<template>
  <input
    v-if="editing"
    ref="input"
    v-model="draft"
    class="inline-input"
    :placeholder="placeholder"
    @keydown.enter.prevent="finish(true)"
    @keydown.esc.prevent="finish(false)"
    @blur="finish(true)"
  />
  <span
    v-else
    class="inline-text"
    :class="{ disabled, empty: !value }"
    tabindex="0"
    @click="start"
    @keydown.enter="start"
  >
    {{ value || placeholder }}
  </span>
</template>

<style scoped>
.inline-text,
.inline-input {
  display: inline-block;
  max-width: calc(100% + 2 * var(--inline-pad-x));
  padding: var(--inline-pad-y) var(--inline-pad-x);
  margin: calc(-1 * var(--inline-pad-y)) calc(-1 * var(--inline-pad-x));
  border: 1px solid transparent;
  border-radius: var(--radius);
  font: inherit;
  line-height: inherit;
}
/* A value to change reads as text; under the pointer, a soft fill: the
   field it opens into. */
.inline-text {
  border-radius: var(--radius);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  vertical-align: bottom;
  cursor: text;
}
.inline-text:not(.disabled):hover {
  background: var(--inline-hover);
  box-shadow: var(--inline-hover-frame);
}
.inline-text.empty {
  color: var(--muted);
}
.inline-text.disabled {
  cursor: default;
}
/* Open, it is a field like the others: filled, with the focus ring. */
.inline-input {
  field-sizing: content;
  min-width: var(--inline-min-w);
  border-color: transparent;
  background: var(--field);
  color: inherit;
  outline: var(--ring-width) solid var(--ring);
  outline-offset: var(--ring-offset);
}
</style>
