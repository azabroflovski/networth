<script setup lang="ts">
import { computed, nextTick, ref } from "vue";
import UiCombobox, { type Option } from "./UiCombobox.vue";

// A choice that reads as plain text until clicked, like UiInlineText.
const props = defineProps<{
  value: string | null;
  options: Option[];
  disabled?: boolean;
  placeholder?: string;
}>();
const emit = defineEmits<{ save: [value: string] }>();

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
  <span v-if="editing" ref="box" class="inline-box" @keydown.esc="editing = false">
    <UiCombobox
      :model-value="value"
      :options="options"
      @update:model-value="choose"
      @update:open="onOpen"
    />
  </span>
  <span
    v-else
    class="inline-text"
    :class="{ disabled, empty: !value }"
    tabindex="0"
    @click="start"
    @keydown.enter="start"
  >
    {{ shown ?? value ?? placeholder }}
  </span>
</template>

<style scoped>
.inline-text {
  display: inline-block;
  max-width: 100%;
  padding: 2px var(--space-2);
  margin: -2px calc(-1 * var(--space-2));
  border: 1px solid transparent;
  border-radius: var(--radius);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  vertical-align: bottom;
  cursor: pointer;
}
.inline-text:not(.disabled):hover {
  border-color: var(--rule-strong);
}
.inline-text.empty {
  color: var(--muted);
}
.inline-text.disabled {
  cursor: default;
}
/* Same box as the text, so the row keeps its height when it opens. */
.inline-box {
  display: block;
  margin: -2px calc(-1 * var(--space-2));
}
.inline-box :deep(.anchor) {
  height: auto;
  border-color: var(--accent);
}
.inline-box :deep(.input) {
  padding: 2px var(--space-2);
  font: inherit;
  line-height: inherit;
}
</style>
