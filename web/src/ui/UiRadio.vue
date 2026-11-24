<script setup lang="ts" generic="T extends string | number | boolean">
// One answer of a few, its words beside the circle; what the answer opens
// (a choice of category, an account to move to) goes in the slot too. card:
// framed, for answers with a line saying what each does (removing an
// account); danger: the one that loses data. The group around is the
// caller's (role="radiogroup").
defineProps<{ value: T; disabled?: boolean; card?: boolean; danger?: boolean }>();
const model = defineModel<T>();
</script>

<template>
  <label class="ui-radio" :class="{ card, danger, on: model === value, off: disabled }">
    <input v-model="model" type="radio" :value="value" :disabled="disabled" />
    <span class="body"><slot /></span>
  </label>
</template>

<style scoped>
.ui-radio {
  display: flex;
  gap: var(--space-2);
  align-items: flex-start;
  cursor: pointer;
}
input {
  flex: none;
  margin: 0.25em 0 0;
  accent-color: var(--accent);
}
.danger input {
  accent-color: var(--danger);
}
.body {
  display: flex;
  flex: 1;
  flex-direction: column;
  gap: var(--space-2);
  min-width: 0;
}
.card {
  gap: var(--space-3);
  padding: var(--space-3);
  border: 1px solid var(--rule);
  border-radius: var(--radius);
}
.card:hover {
  border-color: var(--rule-strong);
}
.card.on {
  border-color: var(--accent);
}
.card.danger.on {
  border-color: var(--danger);
}
.off {
  cursor: default;
  opacity: 0.6;
}
</style>
