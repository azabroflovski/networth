<script setup lang="ts">
// Fields side by side: equal columns, or `columns` as grid columns
// ("minmax(0, 1fr) 110px" for an amount and its currency). On a phone they
// go one under another. A hint about the row as a whole goes under it.
defineProps<{ columns?: string; hint?: string }>();
</script>

<template>
  <div class="ui-field-row">
    <div class="ui-field-row-fields" :style="columns ? { '--columns': columns } : undefined">
      <slot />
    </div>
    <small v-if="hint || $slots.hint" class="ui-field-row-hint">
      <slot name="hint">{{ hint }}</slot>
    </small>
  </div>
</template>

<style scoped>
.ui-field-row {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  gap: var(--space-1);
  min-width: 0;
}
.ui-field-row-fields {
  display: grid;
  grid-template-columns: var(--columns, none);
  grid-auto-columns: minmax(0, 1fr);
  grid-auto-flow: column;
  gap: var(--space-3);
  align-items: start;
}
.ui-field-row-hint {
  color: var(--muted);
  font-size: var(--text-sm);
}
@media (max-width: 640px) {
  .ui-field-row-fields {
    grid-template-columns: minmax(0, 1fr);
    grid-auto-flow: row;
  }
}
</style>
