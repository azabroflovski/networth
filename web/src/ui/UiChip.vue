<script setup lang="ts">
import { PhX } from "@phosphor-icons/vue";
import { t } from "@/lib/i18n";

// A small soft chip, the narrowing of a list in a row over it: a filter by
// its name ("Категория") until one is chosen, then by the choice ("Кафе"),
// a step darker, with a cross that takes it off (`clear`). The chip's
// content is the slot: its button (a menu's trigger) or a field.
defineProps<{ selected?: boolean }>();
const emit = defineEmits<{ clear: [] }>();
</script>

<template>
  <span class="ui-chip" :class="{ selected }">
    <slot />
    <button
      v-if="selected"
      type="button"
      class="clear"
      :aria-label="t('filter.remove')"
      v-tip="t('filter.remove')"
      @click="emit('clear')"
    >
      <PhX />
    </button>
  </span>
</template>

<style scoped>
.ui-chip {
  display: inline-flex;
  flex: none;
  align-items: center;
  height: 36px;
  border-radius: var(--radius);
  background: var(--tile);
  color: var(--secondary);
  white-space: nowrap;
}
.ui-chip:hover,
.ui-chip:has([data-state="open"]) {
  background: var(--tile-hover);
}
.ui-chip.selected {
  background: var(--tile-hover);
  color: var(--fg);
}
.clear {
  display: inline-grid;
  place-items: center;
  height: 100%;
  padding: 0 var(--space-2) 0 var(--space-1);
  border: 0;
  background: none;
  color: var(--muted);
  cursor: pointer;
}
.clear:hover {
  color: var(--fg);
}
.clear svg {
  width: 14px;
  height: 14px;
}
</style>

<style>
/* Unscoped: what the chip holds (a button, often a menu's trigger, or a
   field) comes from its caller. The chip's own height, the text with its
   icon a little apart. */
.ui-chip > button:not(.clear),
.ui-chip > input {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 100%;
  padding: 0 var(--space-3);
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.ui-chip.selected > button:not(.clear) {
  padding-right: var(--space-1);
}
.ui-chip > input {
  field-sizing: content;
  min-width: 10ch;
  max-width: 220px;
  outline: none;
  cursor: text;
}
.ui-chip > button > svg {
  flex: none;
  width: 14px;
  height: 14px;
  color: var(--muted);
}
</style>
