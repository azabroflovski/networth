<script setup lang="ts">
import { PhCaretDown, PhCaretRight, PhCheck, PhDotsThree } from "@phosphor-icons/vue";
import type { Component } from "vue";
import {
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuPortal,
  DropdownMenuRoot,
  DropdownMenuSeparator,
  DropdownMenuSub,
  DropdownMenuSubContent,
  DropdownMenuSubTrigger,
  DropdownMenuTrigger,
} from "reka-ui";

// `keep`: the menu stays open after it, for ticking several.
type Action = {
  label: string;
  icon?: Component;
  checked?: boolean;
  danger?: boolean;
  keep?: boolean;
  select: () => void;
};
// A submenu shows its current choice beside the label (Language · English);
// `empty` is what it says with nothing to choose.
type Submenu = {
  label: string;
  icon?: Component;
  value?: string;
  items: (Action | { heading: string })[];
  empty?: string;
};
export type MenuItem = Action | Submenu | { heading: string } | "separator";

defineOptions({ inheritAttrs: false });
// `empty`: what an empty menu says instead of opening blank. `trigger`: how
// the button looks, the same everywhere — "dots", a row's ⋯ (the icon given
// when the slot is empty); "control", quiet text that reads as a control,
// like "Фильтры" or "Счета в UZS"; "text", quieter still, a label inside
// what a page says, like "Каждый месяц". `caret`: a menu that picks a value
// says so with a small arrow after it. A trigger of its own look goes in the
// `trigger` slot: the caller's element, styled by the caller, made the menu's
// button (the workspace switcher, a word inside a sentence).
defineProps<{
  items: MenuItem[];
  align?: "start" | "end";
  side?: "top" | "bottom";
  empty?: string;
  trigger?: "dots" | "control" | "text";
  caret?: boolean;
}>();
</script>

<template>
  <DropdownMenuRoot :modal="false">
    <DropdownMenuTrigger v-if="$slots.trigger" as-child class="ui-menu-trigger" v-bind="$attrs">
      <slot name="trigger" />
    </DropdownMenuTrigger>
    <DropdownMenuTrigger v-else class="ui-menu-trigger" :class="trigger" v-bind="$attrs">
      <slot><PhDotsThree v-if="trigger === 'dots'" :size="18" weight="bold" /></slot>
      <PhCaretDown v-if="caret" class="ui-menu-caret" />
    </DropdownMenuTrigger>
    <DropdownMenuPortal>
      <DropdownMenuContent
        class="ui-menu-content"
        :side="side ?? 'bottom'"
        :align="align ?? 'start'"
        :side-offset="4"
      >
        <p v-if="!items.length && empty" class="ui-menu-empty">{{ empty }}</p>
        <template v-for="(item, i) in items" :key="i">
          <DropdownMenuSeparator v-if="item === 'separator'" class="ui-menu-separator" />
          <DropdownMenuLabel v-else-if="'heading' in item" class="ui-menu-heading">
            {{ item.heading }}
          </DropdownMenuLabel>
          <DropdownMenuSub v-else-if="'items' in item">
            <DropdownMenuSubTrigger class="ui-menu-item">
              <component :is="item.icon" v-if="item.icon" class="ui-menu-icon" />
              <span class="ui-menu-label">{{ item.label }}</span>
              <span v-if="item.value" class="ui-menu-value">{{ item.value }}</span>
              <PhCaretRight class="ui-menu-icon" />
            </DropdownMenuSubTrigger>
            <DropdownMenuPortal>
              <DropdownMenuSubContent class="ui-menu-content" :side-offset="4">
                <p v-if="!item.items.length && item.empty" class="ui-menu-empty">
                  {{ item.empty }}
                </p>
                <template v-for="(sub, j) in item.items" :key="j">
                  <DropdownMenuLabel v-if="'heading' in sub" class="ui-menu-heading">
                    {{ sub.heading }}
                  </DropdownMenuLabel>
                  <DropdownMenuItem v-else class="ui-menu-item" @select="sub.select">
                    <span class="ui-menu-label">{{ sub.label }}</span>
                    <PhCheck v-if="sub.checked" class="ui-menu-check" />
                  </DropdownMenuItem>
                </template>
              </DropdownMenuSubContent>
            </DropdownMenuPortal>
          </DropdownMenuSub>
          <DropdownMenuItem
            v-else
            class="ui-menu-item"
            :class="{ danger: item.danger }"
            @select="(event: Event) => (item.keep && event.preventDefault(), item.select())"
          >
            <component :is="item.icon" v-if="item.icon" class="ui-menu-icon" />
            <span class="ui-menu-label">{{ item.label }}</span>
            <PhCheck v-if="item.checked" class="ui-menu-check" />
          </DropdownMenuItem>
        </template>
      </DropdownMenuContent>
    </DropdownMenuPortal>
  </DropdownMenuRoot>
</template>

<style>
/* Unscoped: content is portalled to body. */
.ui-menu-trigger {
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.ui-menu-trigger.dots {
  display: inline-grid;
  place-items: center;
  width: var(--control-h-sm);
  height: var(--control-h-sm);
  border-radius: var(--radius);
  color: var(--muted);
}
.ui-menu-trigger.control {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  height: var(--control-h);
  padding: 0 var(--space-2);
  border-radius: var(--radius);
  color: var(--muted);
}
.ui-menu-trigger.dots:hover,
.ui-menu-trigger.dots[data-state="open"],
.ui-menu-trigger.control:hover,
.ui-menu-trigger.control[data-state="open"] {
  background: var(--hover);
  color: var(--fg);
}
.ui-menu-trigger.text {
  display: inline-flex;
  align-items: center;
  gap: 2px;
  padding: 0;
  color: var(--muted);
}
.ui-menu-trigger.text:hover,
.ui-menu-trigger.text[data-state="open"] {
  color: var(--fg);
}
.ui-menu-caret {
  flex: none;
  width: 0.8em;
  height: 0.8em;
}
.ui-menu-content {
  z-index: 30;
  min-width: max(220px, var(--reka-dropdown-menu-trigger-width));
  max-height: min(360px, var(--reka-dropdown-menu-content-available-height));
  overflow-y: auto;
  padding: var(--space-1);
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  font-size: var(--text);
  box-shadow: var(--surface-shadow);
}
.ui-menu-item {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  padding: 5px var(--space-2);
  border-radius: 3px;
  outline: none;
  cursor: default;
}
.ui-menu-item[data-highlighted],
.ui-menu-item[data-state="open"] {
  background: var(--hover);
}
.ui-menu-icon {
  flex: none;
  color: var(--muted);
}
.ui-menu-item.danger,
.ui-menu-item.danger .ui-menu-icon {
  color: var(--danger);
}
.ui-menu-label {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.ui-menu-value {
  color: var(--muted);
  white-space: nowrap;
}
.ui-menu-check {
  flex: none;
}
.ui-menu-empty {
  max-width: 260px;
  margin: 0;
  padding: var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
}
.ui-menu-heading {
  padding: var(--space-1) var(--space-2) 2px;
  color: var(--muted);
  font-size: var(--text-sm);
}
.ui-menu-separator {
  height: 1px;
  margin: var(--space-1) 0;
  background: var(--rule);
}
</style>
