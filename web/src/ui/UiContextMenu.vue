<script setup lang="ts">
import {
  ContextMenuContent,
  ContextMenuItem,
  ContextMenuPortal,
  ContextMenuRoot,
  ContextMenuSeparator,
  ContextMenuTrigger,
} from "reka-ui";
import { PhCheck } from "@phosphor-icons/vue";
import type { MenuItem } from "./UiMenu.vue";

// What can be done with a thing, without a button for it: a right click on
// it, or a long press on a touch screen, opens the menu where it was asked.
// The default slot is the thing itself, made the trigger. Looks as UiMenu
// (styles/popover.css).
defineProps<{ items: Exclude<MenuItem, { heading: string } | { items: unknown }>[] }>();
</script>

<template>
  <ContextMenuRoot :modal="false">
    <ContextMenuTrigger as-child><slot /></ContextMenuTrigger>
    <ContextMenuPortal>
      <ContextMenuContent class="ui-popover ui-context-menu">
        <template v-for="(item, i) in items" :key="i">
          <ContextMenuSeparator v-if="item === 'separator'" class="ui-popover-separator" />
          <ContextMenuItem
            v-else
            class="ui-option"
            :class="{ danger: item.danger }"
            @select="item.select()"
          >
            <component :is="item.icon" v-if="item.icon" class="ui-option-icon" />
            <span class="ui-option-label">{{ item.label }}</span>
            <PhCheck v-if="item.checked" class="ui-option-check" />
          </ContextMenuItem>
        </template>
      </ContextMenuContent>
    </ContextMenuPortal>
  </ContextMenuRoot>
</template>

<style>
/* Unscoped: content is portalled to body. */
.ui-context-menu {
  min-width: 220px;
  max-height: var(--reka-context-menu-content-available-height);
}
</style>
