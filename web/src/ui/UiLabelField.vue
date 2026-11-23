<script setup lang="ts">
import { PhX } from "@phosphor-icons/vue";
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
import { computed, ref } from "vue";
import { t } from "@/lib/i18n";
import type { Option } from "./UiCombobox.vue";

// What an operation is, in one field: the target (a category, or an account
// or person for a transfer) as the first chip, then #tags. Typing searches
// targets; typing "#" searches tags and creates a missing one.
const props = defineProps<{
  options: Option[];
  tags: { id: string; name: string }[];
  create: (name: string) => Promise<string>;
  placeholder?: string;
  invalid?: boolean;
}>();
const target = defineModel<string | null>("target", { default: null });
const tagIds = defineModel<string[]>("tagIds", { default: () => [] });
const search = defineModel<string>("search", { default: "" });

const input = ref<HTMLInputElement>();
const isTag = computed(() => search.value.startsWith("#"));
const term = computed(() => search.value.replace(/^#/, "").trim().toLowerCase());

const targetLabel = computed(() => {
  const option = props.options.find((o) => o.value === target.value);
  return option?.chip ?? option?.label;
});
const chosenTags = computed(() =>
  tagIds.value.flatMap((id) => props.tags.filter((tag) => tag.id === id)),
);

const groups = computed(() => {
  if (isTag.value) {
    const free = props.tags.filter(
      (tag) => !tagIds.value.includes(tag.id) && tag.name.toLowerCase().includes(term.value),
    );
    const exists = props.tags.some((tag) => tag.name.toLowerCase() === term.value);
    const items: Option[] = free.map((tag) => ({ value: `tag:${tag.id}`, label: `#${tag.name}` }));
    if (term.value && !exists) {
      items.push({
        value: `newtag:${term.value}`,
        label: t("tags.create", { name: `#${term.value}` }),
      });
    }
    return [["", items] as const];
  }
  const visible = term.value
    ? props.options.filter((o) => o.label.toLowerCase().includes(term.value))
    : props.options;
  const map = new Map<string, Option[]>();
  for (const option of visible) {
    const key = option.group ?? "";
    map.set(key, [...(map.get(key) ?? []), option]);
  }
  return [...map];
});

async function choose(value: unknown) {
  if (typeof value !== "string") return;
  const typed = search.value.replace(/^#/, "").trim();
  search.value = "";
  if (value.startsWith("tag:")) {
    tagIds.value = [...tagIds.value, value.slice(4)];
  } else if (value.startsWith("newtag:")) {
    const id = await props.create(typed);
    tagIds.value = [...tagIds.value, id];
  } else {
    target.value = value;
  }
  input.value?.focus();
}

// Backspace in an empty field takes off the last chip.
function onBackspace() {
  if (search.value) return;
  if (tagIds.value.length) tagIds.value = tagIds.value.slice(0, -1);
  else target.value = null;
}

const removeTag = (id: string) => (tagIds.value = tagIds.value.filter((x) => x !== id));
</script>

<template>
  <ComboboxRoot
    :model-value="null"
    open-on-focus
    ignore-filter
    reset-search-term-on-blur
    @update:model-value="choose"
  >
    <ComboboxAnchor class="anchor" :data-invalid="invalid || undefined" @click="input?.focus()">
      <span v-if="targetLabel" class="chip target">{{ targetLabel }}</span>
      <span v-for="tag in chosenTags" :key="tag.id" class="chip tag">
        #{{ tag.name }}
        <button
          type="button"
          class="chip-x"
          :aria-label="t('filter.remove')"
          @click.stop="removeTag(tag.id)"
        >
          <PhX :size="10" />
        </button>
      </span>
      <ComboboxInput
        ref="input"
        v-model="search"
        class="input"
        :placeholder="targetLabel ? '' : placeholder"
        @keydown.backspace="onBackspace"
      />
    </ComboboxAnchor>
    <ComboboxPortal>
      <ComboboxContent class="ui-combobox-content" position="popper" :side-offset="2" align="start">
        <ComboboxViewport class="ui-combobox-viewport">
          <ComboboxEmpty class="ui-combobox-empty">{{ t("combobox.empty") }}</ComboboxEmpty>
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
            </ComboboxItem>
          </ComboboxGroup>
        </ComboboxViewport>
        <p v-if="!isTag" class="ui-label-hint">{{ t("label.tag_hint") }}</p>
      </ComboboxContent>
    </ComboboxPortal>
  </ComboboxRoot>
</template>

<style scoped>
.anchor {
  display: flex;
  align-items: center;
  gap: var(--space-1);
  height: var(--control-h);
  padding-left: var(--space-1);
  overflow: hidden;
  border: 1px solid transparent;
  border-radius: var(--radius);
  background: var(--field);
  cursor: text;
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
.chip {
  display: inline-flex;
  flex: none;
  align-items: center;
  gap: 2px;
  max-width: 60%;
  padding: 1px var(--space-1);
  overflow: hidden;
  border-radius: 3px;
  background: var(--hover-strong);
  text-overflow: ellipsis;
  white-space: nowrap;
}
.chip.tag {
  color: var(--muted);
  background: var(--hover);
}
.chip-x {
  display: inline-grid;
  place-items: center;
  padding: 0;
  border: 0;
  background: none;
  color: inherit;
  cursor: pointer;
}
.input {
  flex: 1;
  min-width: 40px;
  height: 100%;
  padding: 0 var(--space-1);
  border: 0;
  background: none;
  outline: none;
}
.input::placeholder {
  color: var(--muted);
}
</style>

<style>
.ui-label-hint {
  margin: 0;
  padding: var(--space-1) var(--space-3) var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
}
</style>
