<script setup lang="ts">
// One field of a form: its caption over the control and, under it, a hint
// or, once something is wrong, the error in its place. A <label>, so a click
// on the caption reaches the control; `as="div"` for a field made of several
// controls (a row of tiles, a choice and a list).
withDefaults(
  defineProps<{ label?: string; hint?: string; error?: string | null; as?: "label" | "div" }>(),
  { as: "label" },
);
</script>

<template>
  <component :is="as" class="ui-field">
    <span v-if="label || $slots.label" class="ui-field-label">
      <slot name="label">{{ label }}</slot>
    </span>
    <slot />
    <small v-if="error" class="ui-field-error">{{ error }}</small>
    <small v-else-if="hint || $slots.hint" class="ui-field-hint">
      <slot name="hint">{{ hint }}</slot>
    </small>
  </component>
</template>

<style scoped>
/* One column that takes the width given, never the control's own: an input
   is wider than a narrow column (the currency's) by default. */
.ui-field {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  gap: var(--space-1);
  min-width: 0;
}
.ui-field-label,
.ui-field-hint {
  color: var(--muted);
  font-size: var(--text-sm);
}
.ui-field-error {
  color: var(--danger);
  font-size: var(--text-sm);
}
</style>
