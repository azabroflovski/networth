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
// The default slot is the thing itself, made the trigger. Looks as UiMenu.
defineProps<{ items: Exclude<MenuItem, { heading: string } | { items: unknown }>[] }>();
</script>

<template>
  <ContextMenuRoot :modal="false">
    <ContextMenuTrigger as-child><slot /></ContextMenuTrigger>
    <ContextMenuPortal>
      <ContextMenuContent class="ui-menu-content">
        <template v-for="(item, i) in items" :key="i">
          <ContextMenuSeparator v-if="item === 'separator'" class="ui-menu-separator" />
          <ContextMenuItem
            v-else
            class="ui-menu-item"
            :class="{ danger: item.danger }"
            @select="item.select()"
          >
            <component :is="item.icon" v-if="item.icon" class="ui-menu-icon" />
            <span class="ui-menu-label">{{ item.label }}</span>
            <PhCheck v-if="item.checked" class="ui-menu-check" />
          </ContextMenuItem>
        </template>
      </ContextMenuContent>
    </ContextMenuPortal>
  </ContextMenuRoot>
</template>
