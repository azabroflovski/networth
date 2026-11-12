<script setup lang="ts">
import { computed } from "vue";
import {
  ComboboxAnchor,
  ComboboxContent,
  ComboboxEmpty,
  ComboboxGroup,
  ComboboxInput,
  ComboboxItem,
  ComboboxLabel,
  ComboboxPortal,
  ComboboxRoot,
  ComboboxViewport,
} from "reka-ui";
import { t } from "@/i18n";

export type Option = { value: string; label: string; group?: string; hint?: string };

const props = defineProps<{ options: Option[]; placeholder?: string; invalid?: boolean }>();
const model = defineModel<string | null>({ default: null });

const groups = computed(() => {
  const map = new Map<string, Option[]>();
  for (const option of props.options) {
    const key = option.group ?? "";
    map.set(key, [...(map.get(key) ?? []), option]);
  }
  return [...map];
});

function label(value: unknown) {
  return props.options.find((o) => o.value === value)?.label ?? "";
}
</script>

<template>
  <ComboboxRoot v-model="model" open-on-focus reset-search-term-on-blur>
    <ComboboxAnchor class="anchor" :data-invalid="invalid || undefined">
      <ComboboxInput class="input" :display-value="label" :placeholder="placeholder" />
    </ComboboxAnchor>
    <ComboboxPortal>
      <ComboboxContent class="content" position="popper" :side-offset="2" align="start">
        <ComboboxViewport class="viewport">
          <ComboboxEmpty class="empty">{{ t("combobox.empty") }}</ComboboxEmpty>
          <ComboboxGroup v-for="[group, items] in groups" :key="group">
            <ComboboxLabel v-if="group" class="group">{{ group }}</ComboboxLabel>
            <ComboboxItem
              v-for="option in items"
              :key="option.value"
              :value="option.value"
              :text-value="option.label"
              class="item"
            >
              <span>{{ option.label }}</span>
              <span v-if="option.hint" class="hint num">{{ option.hint }}</span>
            </ComboboxItem>
          </ComboboxGroup>
        </ComboboxViewport>
      </ComboboxContent>
    </ComboboxPortal>
  </ComboboxRoot>
</template>

<style scoped>
.anchor {
  display: flex;
  height: var(--control-h);
  border: 1px solid var(--rule);
  border-radius: var(--radius);
  background: var(--panel);
}
.anchor:hover {
  border-color: var(--rule-strong);
}
.anchor:focus-within {
  border-color: var(--accent);
}
.anchor[data-invalid] {
  border-color: var(--danger);
}
.input {
  flex: 1;
  min-width: 0;
  padding: 0 var(--space-2);
  border: 0;
  background: none;
  outline: none;
}
.input::placeholder {
  color: var(--muted);
}
</style>

<style>
/* Unscoped: content is portalled to body. */
.content {
  z-index: 10;
  min-width: var(--reka-combobox-trigger-width);
  max-height: min(320px, var(--reka-combobox-content-available-height));
  overflow: auto;
  border: 1px solid var(--rule-strong);
  border-radius: var(--radius);
  background: var(--panel);
  color: var(--fg);
  font-size: var(--text);
}
.content .viewport {
  padding: var(--space-1);
}
.content .group {
  padding: var(--space-2) var(--space-2) var(--space-1);
  color: var(--muted);
  font-size: var(--text-sm);
}
.content .item {
  display: flex;
  justify-content: space-between;
  gap: var(--space-3);
  padding: 5px var(--space-2);
  border-radius: 3px;
  cursor: default;
}
.content .item[data-highlighted] {
  background: var(--accent-soft);
}
.content .item[data-state="checked"] {
  font-weight: 600;
}
.content .hint {
  color: var(--muted);
}
.content .empty {
  padding: var(--space-2);
  color: var(--muted);
}
</style>
