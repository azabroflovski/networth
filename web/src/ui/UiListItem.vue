<script setup lang="ts">
// A row of UiList: what it is on the left, its value or actions on the
// right, a line under it but the last. Its own layout (a grid of columns, a
// row under it) is the caller's: these rules give way (:where).
</script>

<template>
  <li class="ui-list-item"><slot /></li>
</template>

<style scoped>
:where(.ui-list-item) {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  min-height: calc(var(--control-h) + var(--space-1));
  padding: var(--space-1) 0;
  border-bottom: 1px solid var(--rule);
}
:where(.ui-list-item:last-child) {
  border-bottom: 0;
}
</style>
