<script setup lang="ts">
import UiCard from "./UiCard.vue";

// A list on a card: its items are UiListItem, parted by faint lines.
// `plain`: no card, the page's whole content.
defineProps<{ plain?: boolean }>();
</script>

<template>
  <UiCard as="ul" class="ui-list" :plain="plain" rows><slot /></UiCard>
</template>

<style scoped>
.ui-list {
  display: flex;
  flex-direction: column;
}
</style>
