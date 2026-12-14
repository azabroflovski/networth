<script setup lang="ts">
// One field of a form: its caption over the control and, under it, a hint
// or, once something is wrong, the error in its place. A <label>, so a click
// on the caption reaches the control; `as="div"` for a field made of several
// controls (a row of tiles, a choice and a list). inset: the caption small
// inside the control's box, over its value, so the field takes one line.
withDefaults(
  defineProps<{
    label?: string;
    hint?: string;
    error?: string | null;
    as?: "label" | "div";
    inset?: boolean;
  }>(),
  { as: "label" },
);
</script>

<template>
  <component :is="as" class="ui-field" :class="{ inset }">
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
  gap: var(--space-2);
  min-width: 0;
}
/* The label asks, at the text's size; the hint under the field is quiet. */
.ui-field-label {
  color: var(--fg);
}
.ui-field-hint {
  color: var(--muted);
  font-size: var(--text-meta);
}
.ui-field-error {
  color: var(--danger);
  font-size: var(--text-sm);
}
/* The control a little taller, its value lowered under the caption. */
.ui-field.inset {
  position: relative;
  --control-h: 56px;
  --field-pad-top: 18px;
}
.ui-field.inset > .ui-field-label {
  position: absolute;
  top: 9px;
  left: calc(var(--field-pad-x) + 1px);
  z-index: 1;
  color: var(--muted);
  font-size: var(--text-sm);
  line-height: 1.2;
  pointer-events: none;
}
</style>
