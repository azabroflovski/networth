<script setup lang="ts">
// What a page says in words before its numbers: a sentence or two, read
// first, in a column narrow enough to read.
</script>

<template>
  <p class="ui-lead"><slot /></p>
</template>

<style scoped>
.ui-lead {
  max-width: 640px;
  margin: 0;
  font-size: var(--text-lg);
  line-height: 1.6;
}
</style>
