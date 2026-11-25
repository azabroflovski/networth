<script setup lang="ts">
// A soft grey block with large rounded corners: the ground of a list or of
// anything a page sets apart among others (the home page's blocks). `plain`:
// no ground, for what is a page's whole content (one list, one table): its
// text on the page's edge. `as`: its element.
defineProps<{ as?: string; plain?: boolean }>();
</script>

<template>
  <component :is="as ?? 'div'" class="ui-card" :class="{ plain }"><slot /></component>
</template>

<style scoped>
.ui-card {
  margin: 0;
  padding: var(--space-2) var(--space-3);
  border-radius: var(--radius-xl);
  background: var(--tile);
  list-style: none;
}
.ui-card.plain {
  --mark-ground: var(--tile);
  padding: 0;
  border-radius: 0;
  background: none;
}
</style>
