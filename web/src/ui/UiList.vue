<script setup lang="ts">
// A list of rows parted by thin lines, as in the settings (sessions, tags,
// members): its items are UiListItem. The width is the caller's (class).
</script>

<template>
  <ul class="ui-list">
    <slot />
  </ul>
</template>

<style scoped>
.ui-list {
  margin: 0;
  padding: 0;
  list-style: none;
}
</style>
