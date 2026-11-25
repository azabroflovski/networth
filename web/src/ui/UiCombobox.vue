<script setup lang="ts">
import { computed } from "vue";
import {
  ComboboxAnchor,
  ComboboxContent,
  ComboboxEmpty,
  ComboboxGroup,
  ComboboxInput,
  ComboboxItem,
  ComboboxItemIndicator,
  ComboboxLabel,
  ComboboxPortal,
  ComboboxRoot,
  ComboboxViewport,
} from "reka-ui";
import { PhCheck } from "@phosphor-icons/vue";
import { t } from "@/lib/i18n";

// `chip`: how a chosen option reads where it is shown alone (UiInlineCombobox).
export type Option = { value: string; label: string; group?: string; hint?: string; chip?: string };

// `none` names a first option that takes the choice back (to null), offered
// once something is chosen: "No category" for a category picked by mistake.
const props = defineProps<{
  options: Option[];
  placeholder?: string;
  invalid?: boolean;
  defaultOpen?: boolean;
  none?: string;
  // The field a value edited in place opens into, in the value's own box.
  inline?: boolean;
}>();
const model = defineModel<string | null>({ default: null });
const NONE = "__none";
const selected = computed({
  get: () => model.value,
  set: (value: string | null) => (model.value = value === NONE ? null : value),
});
const offersNone = computed(() => !!props.none && model.value !== null && !search.value.trim());
const search = defineModel<string>("search", { default: "" });
const emit = defineEmits<{ "update:open": [open: boolean] }>();

// By the label or the hint: a currency by its code or its name.
const visible = computed(() => {
  const term = search.value.trim().toLowerCase();
  if (!term) return props.options;
  return props.options.filter((o) =>
    [o.label, o.hint ?? ""].some((text) => text.toLowerCase().includes(term)),
  );
});

const groups = computed(() => {
  const map = new Map<string, Option[]>();
  for (const option of visible.value) {
    const key = option.group ?? "";
    map.set(key, [...(map.get(key) ?? []), option]);
  }
  return [...map];
});

// In a form the chosen label is selected, so typing replaces it. In place it
// reads as the word it was: empty, the chosen label as its hint, typing
// searches.
function onFocus(event: FocusEvent) {
  search.value = "";
  if (!props.inline) (event.target as HTMLInputElement).select();
}

// The input shows the chosen label; until the user types something else it
// is not a search, so every option stays listed.
function onType(text: string) {
  search.value = text === label(model.value) ? "" : text;
}

function label(value: unknown) {
  return props.options.find((o) => o.value === value)?.label ?? "";
}
</script>

<template>
  <ComboboxRoot
    v-model="selected"
    @update:open="(open: boolean) => emit('update:open', open)"
    :default-open="defaultOpen"
    open-on-focus
    reset-search-term-on-blur
    ignore-filter
  >
    <ComboboxAnchor class="anchor" :class="{ inline }" :data-invalid="invalid || undefined">
      <ComboboxInput
        class="input"
        :display-value="inline ? () => '' : label"
        :placeholder="inline ? label(model) || placeholder : placeholder"
        @update:model-value="onType"
        @focus="onFocus"
      />
    </ComboboxAnchor>
    <ComboboxPortal>
      <ComboboxContent class="ui-combobox-content" position="popper" :side-offset="2" align="start">
        <ComboboxViewport class="ui-combobox-viewport">
          <ComboboxEmpty class="ui-combobox-empty">{{ t("combobox.empty") }}</ComboboxEmpty>
          <ComboboxItem
            v-if="offersNone"
            :value="NONE"
            :text-value="none"
            class="ui-combobox-item ui-combobox-none"
          >
            {{ none }}
          </ComboboxItem>
          <ComboboxGroup v-for="[group, items] in groups" :key="group">
            <ComboboxLabel v-if="group" class="ui-combobox-group">{{ group }}</ComboboxLabel>
            <ComboboxItem
              v-for="option in items"
              :key="option.value"
              :value="option.value"
              :text-value="option.label"
              class="ui-combobox-item"
            >
              <span>{{ option.label }}</span>
              <span v-if="option.hint" class="ui-combobox-hint num">{{ option.hint }}</span>
              <ComboboxItemIndicator class="ui-combobox-check"><PhCheck /></ComboboxItemIndicator>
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
  border: 1px solid transparent;
  border-radius: var(--radius);
  background: var(--field);
}
.anchor:hover {
  background: var(--field-hover);
}
.anchor:focus-within {
  background: var(--field-focus);
  outline: var(--ring-width) solid var(--ring);
  outline-offset: var(--ring-offset);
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
.anchor.inline {
  display: inline-flex;
  max-width: calc(100% + 2 * var(--inline-pad-x));
  height: auto;
  margin: calc(-1 * var(--inline-pad-y)) calc(-1 * var(--inline-pad-x));
}
/* In place: the word's own box, its soft fill, no frame or ring. */
.anchor.inline,
.anchor.inline:hover,
.anchor.inline:focus-within {
  background: var(--inline-edit);
  box-shadow: var(--inline-hover-frame);
  outline: none;
}
.inline .input {
  field-sizing: content;
  min-width: var(--inline-min-w);
  padding: var(--inline-pad-y) var(--inline-pad-x);
  font: inherit;
  line-height: inherit;
}
.input::placeholder {
  color: var(--muted);
}
</style>

<style>
/* Unscoped: content is portalled to body. */
/* Above dialogs (20–21), like the other popups. */
.ui-combobox-content {
  z-index: 30;
  min-width: max(var(--reka-combobox-trigger-width), 12rem);
  max-height: min(320px, var(--reka-combobox-content-available-height));
  overflow: auto;
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  font-size: var(--text);
  box-shadow: var(--surface-shadow);
}
.ui-combobox-viewport {
  padding: var(--space-1);
}
.ui-combobox-group {
  padding: var(--space-2) var(--space-2) var(--space-1);
  color: var(--muted);
  font-size: var(--text-sm);
}
.ui-combobox-item {
  display: flex;
  justify-content: space-between;
  gap: var(--space-3);
  padding: 5px var(--space-2);
  border-radius: 3px;
  cursor: default;
}
.ui-combobox-item:focus-visible {
  outline: none;
}
.ui-combobox-item[data-highlighted] {
  background: var(--hover);
}
.ui-combobox-item[data-state="checked"] {
  font-weight: 600;
}
.ui-combobox-check {
  display: inline-flex;
  align-items: center;
  margin-left: auto;
  color: var(--fg);
}
.ui-combobox-hint + .ui-combobox-check {
  margin-left: 0;
}
.ui-combobox-hint,
.ui-combobox-none {
  color: var(--muted);
}
.ui-combobox-empty {
  padding: var(--space-2);
  color: var(--muted);
}
</style>
