<script setup lang="ts" generic="T extends string">
import { PhCaretDown, PhCheck } from "@phosphor-icons/vue";
import {
  SelectContent,
  SelectItem,
  SelectItemIndicator,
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
      <SelectContent
        class="ui-popover ui-select-content"
        position="popper"
        :side-offset="2"
        align="start"
      >
        <SelectViewport>
          <SelectItem
            v-for="option in options"
            :key="option.value"
            :value="option.value"
            class="ui-option"
          >
            <SelectItemText class="ui-option-label">{{ option.label }}</SelectItemText>
            <span v-if="option.hint" class="ui-option-hint">{{ option.hint }}</span>
            <SelectItemIndicator class="ui-option-check"><PhCheck /></SelectItemIndicator>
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
  padding: var(--field-pad-top, 0) var(--field-pad-x) 0;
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
/* Unscoped: content is portalled to body; its surface and rows are
   styles/popover.css. As wide as the field, never narrow under a short
   word. */
.ui-select-content {
  min-width: max(var(--reka-select-trigger-width), 12rem);
  max-height: min(320px, var(--reka-select-content-available-height));
}
</style>
