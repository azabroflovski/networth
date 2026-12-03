<script setup lang="ts">
import type { Component } from "vue";
import { RouterLink, type RouteLocationRaw } from "vue-router";

// A soft rounded block: an icon on top, the figure large (the default slot)
// under it, what it is below. A link with `to`; with `add`, a button: the
// way to add one more at the end of the tiles, quiet and dashed, its words
// in the slot; else a still figure.
defineProps<{ to?: RouteLocationRaw; icon?: Component; label?: string; add?: boolean }>();
defineEmits<{ click: [] }>();
</script>

<template>
  <component
    :is="to ? RouterLink : add ? 'button' : 'div'"
    :to="to"
    :type="add ? 'button' : undefined"
    class="ui-tile"
    :class="{ add }"
    @click="$emit('click')"
  >
    <component :is="icon" v-if="icon" class="icon" />
    <span class="body">
      <span class="figure"><slot /></span>
      <span v-if="label" class="label">{{ label }}</span>
    </span>
  </component>
</template>

<style scoped>
.ui-tile {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  justify-content: space-between;
  gap: var(--space-4);
  min-width: 0;
  min-height: 76px;
  padding: var(--space-4);
  border: 1px solid transparent;
  border-radius: var(--radius-xl);
  background: var(--tile);
  color: inherit;
  font: inherit;
  text-align: left;
  text-decoration: none;
  cursor: pointer;
}
/* With an icon on top, room for it over the figure. */
.ui-tile:has(.icon) {
  min-height: 116px;
}
a.ui-tile:hover,
button.ui-tile:hover {
  background: var(--tile-hover);
}
div.ui-tile {
  cursor: default;
}
/* Adding one more: the plus beside its words, as tall as the figures'
   tiles without an icon. */
.ui-tile.add,
.ui-tile.add:has(.icon) {
  flex-direction: row;
  align-items: center;
  justify-content: flex-start;
  gap: var(--space-2);
  min-height: 76px;
}
.ui-tile.add .body {
  align-self: center;
}
.ui-tile.add .icon {
  width: 20px;
  height: 20px;
}
.ui-tile.add {
  border: 1px dashed var(--rule-strong);
  background: none;
  color: var(--secondary);
}
.ui-tile.add:hover {
  background: var(--tile);
  color: var(--fg);
}
.icon {
  flex: none;
  width: 26px;
  height: 26px;
  color: var(--secondary);
}
.body {
  display: flex;
  flex-direction: column;
  align-self: stretch;
  min-width: 0;
}
.figure,
.label {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.figure {
  font-size: var(--text-lg);
  font-weight: 600;
  letter-spacing: var(--tracking-tight);
}
.add .figure {
  font-size: var(--text);
  font-weight: 500;
  letter-spacing: normal;
}
.label {
  color: var(--muted);
  font-size: var(--text-meta);
}
</style>
