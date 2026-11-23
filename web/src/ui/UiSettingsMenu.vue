<script setup lang="ts">
import { PhGearSix } from "@phosphor-icons/vue";
import UiMenu, { type MenuItem } from "./UiMenu.vue";

// The settings of the object a page is about (an account, a person): a
// quiet gear by the page's other buttons, of their height, unframed as the
// other icon buttons are, lit on hover. Rows of a list keep their ⋯ for
// the actions of one item.
defineProps<{ items: MenuItem[]; label: string }>();
</script>

<template>
  <UiMenu :items="items" align="end" class="ui-settings-menu" :aria-label="label">
    <PhGearSix :size="18" />
  </UiMenu>
</template>

<style>
/* Unscoped: the trigger is rendered by UiMenu. */
.ui-settings-menu {
  display: inline-grid;
  place-items: center;
  width: var(--control-h);
  height: var(--control-h);
  border-radius: var(--radius);
  color: var(--muted);
}
.ui-settings-menu:hover,
.ui-settings-menu[data-state="open"] {
  background: var(--hover);
  color: var(--fg);
}
</style>
