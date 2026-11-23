<script setup lang="ts">
// A yes or no with its words beside it, and a hint under them if needed.
defineProps<{ hint?: string }>();
const model = defineModel<boolean>({ default: false });
</script>

<template>
  <label class="ui-checkbox">
    <input v-model="model" type="checkbox" />
    <span>
      <slot />
      <small v-if="hint">{{ hint }}</small>
    </span>
  </label>
</template>

<style scoped>
.ui-checkbox {
  display: flex;
  align-items: flex-start;
  gap: var(--space-2);
  cursor: pointer;
}
input {
  margin: 3px 0 0;
  accent-color: var(--accent);
}
small {
  display: block;
  color: var(--muted);
  font-size: var(--text-sm);
}
</style>
