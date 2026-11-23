<script setup lang="ts">
// inline: the field a value edited in place opens into, in the value's own
// box (--inline-pad-*), so the row keeps still.
defineProps<{ invalid?: boolean; inline?: boolean }>();
const model = defineModel<string>({ default: "" });
</script>

<template>
  <input v-model="model" class="field" :class="{ inline }" :aria-invalid="invalid || undefined" />
</template>

<style scoped>
.field {
  width: 100%;
  min-width: 0;
  height: var(--control-h);
  padding: 0 var(--space-2);
  border: 1px solid transparent;
  border-radius: var(--radius);
  background: var(--field);
}
.field:hover {
  background: var(--field-hover);
}
.field:focus {
  background: var(--field-focus);
  outline: var(--ring-width) solid var(--ring);
  outline-offset: var(--ring-offset);
}
.field[aria-invalid] {
  border-color: var(--danger);
}
.field.inline {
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
.field::placeholder {
  color: var(--muted);
}
</style>
