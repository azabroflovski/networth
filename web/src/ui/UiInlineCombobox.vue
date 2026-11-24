<script setup lang="ts">
import { computed, nextTick, ref, watch } from "vue";
import { PhCaretDown } from "@phosphor-icons/vue";
import UiCombobox, { type Option } from "./UiCombobox.vue";
import UiSelect from "./UiSelect.vue";

// A choice that reads as plain text until clicked, like UiInlineText. A short
// fixed list opens as a plain list (UiSelect); a long one, or one that grows
// (`searchable`: accounts, categories), with a search field. `editing` may be
// held outside (one cell of a table at a time): asked to start, the holder
// decides. `none` offers taking the choice back (`clear`). The slot shows the
// value its own way.
const props = defineProps<{
  value: string | null;
  options: Option[];
  disabled?: boolean;
  placeholder?: string;
  searchable?: boolean;
  none?: string;
  // The text of what holds it (a chip): no frame, width or padding of its own.
  bare?: boolean;
  // In a table's rows, where every cell would carry one: the caret shows only
  // under the pointer.
  quiet?: boolean;
}>();
const emit = defineEmits<{ save: [value: string]; clear: [] }>();

const SHORT = 8;
const short = computed(
  () => !props.searchable && props.options.length <= SHORT && !props.options.some((o) => o.group),
);
const editing = defineModel<boolean>("editing", { default: false });
const shown = computed(() => {
  const option = props.options.find((o) => o.value === props.value);
  return option?.chip ?? option?.label;
});
const box = ref<HTMLElement>();

function start() {
  if (!props.disabled) editing.value = true;
}

watch(editing, async (on) => {
  if (!on) return;
  await nextTick();
  box.value?.querySelector("input")?.focus();
});

function choose(value: string | null) {
  editing.value = false;
  if (value === props.value) return;
  if (value) emit("save", value);
  else if (props.none) emit("clear");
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
    :class="{ bare, quiet }"
    :model-value="value ?? undefined"
    :options="options"
    :placeholder="placeholder"
    :disabled="disabled"
    @update:model-value="(v) => v && v !== value && emit('save', v)"
  />
  <span v-else-if="editing" ref="box" class="inline-box" @keydown.esc="editing = false">
    <UiCombobox
      inline
      :model-value="value"
      :options="options"
      :none="none"
      @update:model-value="choose"
      @update:open="onOpen"
    />
  </span>
  <span
    v-else
    class="ui-inline-choice"
    :class="{ disabled, bare, quiet, empty: !value }"
    tabindex="0"
    @click="start"
    @keydown.enter="start"
  >
    <span><slot>{{ shown ?? value ?? placeholder }}</slot></span>
    <PhCaretDown :size="12" />
  </span>
</template>

<style scoped>
.empty {
  color: var(--muted);
}
.inline-box {
  display: block;
}
</style>
