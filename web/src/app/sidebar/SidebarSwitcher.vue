<script setup lang="ts">
import { PhCaretUpDown } from "@phosphor-icons/vue";
</script>

<template>
  <!-- The row the workspace's and the user's menus open from, shaped as the
       sidebar's pages; made the menu's button by UiMenu's trigger slot. -->
  <button type="button" class="switcher">
    <slot />
    <PhCaretUpDown class="caret" />
  </button>
</template>

<style scoped>
.switcher {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  width: 100%;
  min-height: 44px;
  padding: 0 var(--space-3);
  border: 0;
  border-radius: var(--radius-lg);
  background: none;
  text-align: left;
  cursor: pointer;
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
