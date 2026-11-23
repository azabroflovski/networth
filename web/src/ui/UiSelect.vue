<script setup lang="ts" generic="T extends string">
import { PhCaretDown } from "@phosphor-icons/vue";
import {
  SelectContent,
  SelectItem,
  SelectItemText,
  SelectPortal,
  SelectRoot,
  SelectTrigger,
  SelectValue,
  SelectViewport,
} from "reka-ui";

export type SelectOption<V extends string = string> = { value: V; label: string; hint?: string };

withDefaults(
  defineProps<{
    options: SelectOption<T>[];
    placeholder?: string;
    inline?: boolean;
    disabled?: boolean;
  }>(),
  { inline: false },
);
const model = defineModel<T>();
defineOptions({ inheritAttrs: false });
</script>

<template>
  <SelectRoot v-model="model" :disabled="disabled">
    <SelectTrigger :class="inline ? 'ui-inline-choice' : 'trigger'" v-bind="$attrs">
      <span><SelectValue :placeholder="placeholder" /></span>
      <PhCaretDown class="chevron" :size="12" />
    </SelectTrigger>
    <SelectPortal>
      <SelectContent class="ui-select-content" position="popper" :side-offset="2" align="start">
        <SelectViewport class="ui-select-viewport">
          <SelectItem
            v-for="option in options"
            :key="option.value"
            :value="option.value"
            class="ui-select-item"
          >
            <SelectItemText>{{ option.label }}</SelectItemText>
            <span v-if="option.hint" class="ui-select-hint">{{ option.hint }}</span>
          </SelectItem>
        </SelectViewport>
      </SelectContent>
    </SelectPortal>
  </SelectRoot>
</template>

<style scoped>
.trigger {
  display: inline-flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-2);
  width: 100%;
  min-width: 0;
  height: var(--control-h);
  padding: 0 var(--space-2);
  border: 1px solid transparent;
  border-radius: var(--radius);
  background: var(--field);
  cursor: pointer;
  text-align: left;
  white-space: nowrap;
}
.trigger:hover {
  background: var(--field-hover);
}
.trigger:focus-visible,
.trigger[data-state="open"] {
  background: var(--field-focus);
  outline: var(--ring-width) solid var(--ring);
  outline-offset: var(--ring-offset);
}
.trigger[data-placeholder] {
  color: var(--muted);
}
.trigger[data-disabled] {
  cursor: default;
  opacity: 0.6;
}
.chevron {
  flex: none;
  color: var(--muted);
}
</style>

<style>
/* Unscoped: content is portalled to body. */
.ui-select-content {
  z-index: 30;
  /* As wide as the field, and never narrow under a short word. */
  min-width: max(var(--reka-select-trigger-width), 12rem);
  max-height: min(320px, var(--reka-select-content-available-height));
  overflow: auto;
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  font-size: var(--text);
  box-shadow: var(--surface-shadow);
}
.ui-select-viewport {
  padding: var(--space-1);
}
.ui-select-item {
  display: flex;
  justify-content: space-between;
  gap: var(--space-3);
  padding: 5px var(--space-2);
  border-radius: 3px;
  outline: none;
  cursor: default;
}
.ui-select-item:focus-visible {
  outline: none;
}
.ui-select-item[data-highlighted] {
  background: var(--hover);
}
.ui-select-item[data-state="checked"] {
  font-weight: 600;
}
.ui-select-hint {
  color: var(--muted);
}
</style>
