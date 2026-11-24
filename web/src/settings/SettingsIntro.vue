<script setup lang="ts">
// What a section of the settings is about, a sentence or two under its
// title, close to it as its subtitle: full size to read easily, in the
// secondary colour so the title and the section's own rows lead.
</script>

<template>
  <p class="intro"><slot /></p>
</template>

<style scoped>
.intro {
  max-width: 560px;
  margin: calc(-1 * var(--space-2)) 0 var(--space-4);
  color: var(--secondary);
  line-height: 1.5;
}
</style>
