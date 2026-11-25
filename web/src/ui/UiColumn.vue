<script setup lang="ts">
// A page's content in a narrow column in the middle (--column-w): a page of
// one list to read. Its width is what its rows fold by.
</script>

<template>
  <div class="ui-column"><slot /></div>
</template>

<style scoped>
.ui-column {
  max-width: var(--column-w);
  margin-inline: auto;
  container-type: inline-size;
}
</style>
