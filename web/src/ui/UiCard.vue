<script setup lang="ts">
// A soft grey block with large rounded corners: the ground of a list or of
// anything a page sets apart among others (the home page's blocks). Rows in
// it (lists, tables, a day's operations) run edge to edge: their own inset,
// no rounding, lit a step darker than the card (--row-out, --row-radius,
// --row-hover; with `rows` the card has no padding of its own and clips
// them to its corners). `plain`:
// no ground, for what is a page's whole content (one list, one table): its
// text on the page's edge. `as`: its element.
defineProps<{ as?: string; plain?: boolean; rows?: boolean }>();
</script>

<template>
  <component :is="as ?? 'div'" class="ui-card" :class="{ plain, rows }"><slot /></component>
</template>

<style scoped>
.ui-card {
  --row-pad-x: var(--space-4);
  --row-out: 0px;
  --row-radius: 0;
  --row-hover: var(--tile-hover);
  margin: 0;
  padding: var(--space-2) var(--space-3);
  border-radius: var(--radius-xl);
  background: var(--tile);
  list-style: none;
}
.ui-card.rows {
  overflow: hidden;
  padding: 0;
}
/* No card: the rows' band reaches past the text, on the page's ground. */
.ui-card.plain {
  overflow: visible;
  --row-pad-x: var(--space-2);
  --row-out: var(--row-pad-x);
  --row-radius: var(--radius-lg);
  --row-hover: var(--hover-soft);
  --mark-ground: var(--tile);
  padding: 0;
  border-radius: 0;
  background: none;
}
</style>
