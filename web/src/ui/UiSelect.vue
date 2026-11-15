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
    plain?: boolean;
    disabled?: boolean;
  }>(),
  { plain: false },
);
const model = defineModel<T>();
defineOptions({ inheritAttrs: false });
</script>

<template>
  <SelectRoot v-model="model" :disabled="disabled">
    <SelectTrigger class="trigger" :class="{ plain }" v-bind="$attrs">
      <SelectValue :placeholder="placeholder" />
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
  border: 1px solid var(--rule);
  border-radius: var(--radius);
  background: var(--bg);
  cursor: pointer;
  text-align: left;
  white-space: nowrap;
}
.trigger:hover {
  border-color: var(--rule-strong);
}
.trigger:focus-visible,
.trigger[data-state="open"] {
  border-color: var(--accent);
  outline: none;
}
.trigger[data-placeholder] {
  color: var(--muted);
}
.trigger[data-disabled] {
  cursor: default;
  opacity: 0.6;
}
.trigger.plain {
  width: auto;
  border-color: transparent;
  background: none;
}
.trigger.plain:hover {
  background: var(--hover);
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
  min-width: var(--reka-select-trigger-width);
  max-height: min(320px, var(--reka-select-content-available-height));
  overflow: auto;
  border: 1px solid var(--rule-strong);
  border-radius: var(--radius);
  background: var(--raised);
  color: var(--fg);
  font-size: var(--text);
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
