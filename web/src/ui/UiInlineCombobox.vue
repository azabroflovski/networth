<script setup lang="ts">
import { computed, nextTick, ref } from "vue";
import { PhCaretDown } from "@phosphor-icons/vue";
import UiCombobox, { type Option } from "./UiCombobox.vue";
import UiSelect from "./UiSelect.vue";

// A choice that reads as plain text until clicked, like UiInlineText. A short
// fixed list opens as a plain list (UiSelect); a long one, or one that grows
// (`searchable`: accounts, categories), with a search field.
const props = defineProps<{
  value: string | null;
  options: Option[];
  disabled?: boolean;
  placeholder?: string;
  searchable?: boolean;
  // The text of what holds it (a chip): no frame, width or padding of its own.
  bare?: boolean;
}>();
const emit = defineEmits<{ save: [value: string] }>();

const SHORT = 8;
const short = computed(
  () => !props.searchable && props.options.length <= SHORT && !props.options.some((o) => o.group),
);
const editing = ref(false);
const shown = computed(() => {
  const option = props.options.find((o) => o.value === props.value);
  return option?.chip ?? option?.label;
});
const box = ref<HTMLElement>();

async function start() {
  if (props.disabled) return;
  editing.value = true;
  await nextTick();
  box.value?.querySelector("input")?.focus();
}

function choose(value: string | null) {
  editing.value = false;
  if (value && value !== props.value) emit("save", value);
}

// Editing ends when the list closes (a choice, Esc, a click elsewhere), not
// when focus moves: the list is portalled outside, and inside a dialog the
// dialog takes the focus while an item is clicked.
function onOpen(open: boolean) {
  if (!open) setTimeout(() => (editing.value = false));
}
</script>

<template>
  <UiSelect
    v-if="short"
    inline
    :class="{ bare }"
    :model-value="value ?? undefined"
    :options="options"
    :placeholder="placeholder"
    :disabled="disabled"
    @update:model-value="(v) => v && v !== value && emit('save', v)"
  />
  <span v-else-if="editing" ref="box" class="inline-box" @keydown.esc="editing = false">
    <UiCombobox
      :model-value="value"
      :options="options"
      @update:model-value="choose"
      @update:open="onOpen"
    />
  </span>
  <span
    v-else
    class="ui-inline-choice"
    :class="{ disabled, bare, empty: !value }"
    tabindex="0"
    @click="start"
    @keydown.enter="start"
  >
    <span>{{ shown ?? value ?? placeholder }}</span>
    <PhCaretDown :size="12" />
  </span>
</template>

<style scoped>
.empty {
  color: var(--muted);
}
/* Same box as the text, so the row keeps its height when it opens. */
.inline-box {
  display: block;
  margin: -2px calc(-1 * var(--space-2));
}
.inline-box :deep(.anchor) {
  height: auto;
}
.inline-box :deep(.input) {
  padding: 2px var(--space-2);
  font: inherit;
  line-height: inherit;
}
</style>
