<script setup lang="ts">
import { type RouteLocationRaw, RouterLink } from "vue-router";

// A row of a group: a name and, after it, what it holds (the amount slot),
// leading to its page (`to`), or a button (showing the archived ones).
// `muted`: archived, settled, or a toggle.
defineProps<{ to?: RouteLocationRaw; current?: boolean; muted?: boolean }>();
</script>

<template>
  <component
    :is="to ? RouterLink : 'button'"
    :to="to"
    :type="to ? undefined : 'button'"
    class="row"
    :class="{ current, muted }"
  >
    <span class="label"><slot /></span>
    <span v-if="$slots.amount" class="amount"><slot name="amount" /></span>
  </component>
</template>

<style scoped>
.row {
  display: flex;
  justify-content: space-between;
  gap: var(--space-3);
  width: 100%;
  padding: 6px var(--space-2);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--fg);
  font: inherit;
  text-align: left;
  text-decoration: none;
}
/* Apart a little: the lit one never touches the next. */
.row + .row {
  margin-top: 2px;
}
.row:hover,
.row.current {
  background: var(--hover);
}
.row.muted {
  color: var(--muted);
  cursor: pointer;
}
.label {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
/* A balance never wraps or shrinks: the name gives way. Several (a person
   owing in two currencies) stand one under another. */
.amount {
  display: flex;
  flex-direction: column;
  flex-shrink: 0;
  align-items: flex-end;
  white-space: nowrap;
}
</style>
