<script setup lang="ts" generic="T extends string">
// Plain tabs on a rule: one of a few lists or forms at a time. pills: no
// rule, the chosen one lit (a form's kinds over its fields).
defineProps<{ options: { value: T; label: string; tip?: string }[]; pills?: boolean }>();
const model = defineModel<T>({ required: true });
</script>

<template>
  <div class="ui-tabs" :class="{ pills }" role="tablist">
    <button
      v-for="option in options"
      :key="option.value"
      v-tip="option.tip"
      type="button"
      role="tab"
      :aria-selected="model === option.value"
      @click="model = option.value"
    >
      {{ option.label }}
    </button>
  </div>
</template>

<style scoped>
.ui-tabs {
  display: flex;
  gap: var(--space-4);
}
button {
  margin-bottom: -1px;
  padding: var(--space-2) 0;
  border: 0;
  border-bottom: 2px solid transparent;
  background: none;
  color: var(--muted);
  font: inherit;
  cursor: pointer;
}
button:hover {
  color: var(--fg);
}
/* The chosen one by its colour and line, not its weight: the words keep
   their width, so the tabs do not shift. */
button[aria-selected="true"] {
  border-bottom-color: var(--accent);
  color: var(--fg);
}
.pills {
  flex-wrap: wrap;
  gap: var(--space-1);
}
.pills button {
  margin: 0;
  padding: var(--space-1) var(--space-3);
  border: 0;
  border-radius: var(--radius);
}
.pills button[aria-selected="true"] {
  background: var(--hover);
}
</style>
