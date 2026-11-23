<script setup lang="ts">
import { PhCaretUpDown } from "@phosphor-icons/vue";
</script>

<template>
  <!-- The full-width row the workspace's and the user's menus open from;
       made the menu's button by UiMenu's trigger slot. -->
  <button type="button" class="switcher">
    <slot />
    <PhCaretUpDown class="caret" />
  </button>
</template>

<style scoped>
.switcher {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  width: 100%;
  padding: 6px var(--space-2);
  border-radius: var(--radius);
  text-align: left;
}
.switcher:hover,
.switcher[data-state="open"] {
  background: var(--hover);
}
.caret {
  flex: none;
  color: var(--muted);
}
</style>
