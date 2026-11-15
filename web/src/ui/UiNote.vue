<script setup lang="ts">
// A quiet remark beside what a page says: what is left out, which part of
// the money it is about, a fact on the side.
</script>

<template>
  <p class="ui-note"><slot /></p>
</template>

<style scoped>
.ui-note {
  max-width: 640px;
  margin: 0;
  color: var(--muted);
  font-size: var(--text-sm);
}
</style>
