<script setup lang="ts" generic="T extends string">
// Plain tabs on a rule: one of a few lists or forms at a time.
defineProps<{ options: { value: T; label: string; tip?: string }[] }>();
const model = defineModel<T>({ required: true });
</script>

<template>
  <div class="ui-tabs" role="tablist">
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
button[aria-selected="true"] {
  border-bottom-color: var(--accent);
  color: var(--fg);
  font-weight: 500;
}
</style>
