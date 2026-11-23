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
  <UiMenu :items="items" align="end">
    <template #trigger>
      <button type="button" class="gear" :aria-label="label">
        <PhGearSix :size="18" />
      </button>
    </template>
  </UiMenu>
</template>

<style scoped>
.gear {
  display: inline-grid;
  place-items: center;
  width: var(--control-h);
  height: var(--control-h);
  border-radius: var(--radius);
  color: var(--muted);
}
.gear:hover,
.gear[data-state="open"] {
  background: var(--hover);
  color: var(--fg);
}
</style>
