<script setup lang="ts">
import { EditableArea, EditableInput, EditablePreview, EditableRoot } from "reka-ui";
import { computed, nextTick, ref } from "vue";

// A value changed where it is shown (Reka's Editable): a click puts the caret
// where it was clicked (a keyboard focus, at the end); a formatted value (an
// amount, `editValue`) is selected whole instead, as it is typed anew.
// Enter or a click away saves, Esc puts it back. The field is drawn as the text it replaces, so only the caret tells
// it is being typed in. `value` is what is shown; `editValue`, what typing
// starts from when the shown one is formatted (an amount).
const props = defineProps<{
  value: string;
  disabled?: boolean;
  placeholder?: string;
  // An empty value is saved too (clearing a description).
  clearable?: boolean;
  editValue?: string;
  label?: string;
}>();
const emit = defineEmits<{ save: [value: string] }>();

const start = computed(() => props.editValue ?? props.value);

const area = ref<{ $el: HTMLElement }>();
let clickedAt: number | null = null;

// Where in the text a click fell, as an offset into it.
function caretAt(event: MouseEvent): number | null {
  const doc = document as Document & {
    caretPositionFromPoint?: (x: number, y: number) => { offset: number } | null;
  };
  if (doc.caretPositionFromPoint)
    return doc.caretPositionFromPoint(event.clientX, event.clientY)?.offset ?? null;
  return document.caretRangeFromPoint?.(event.clientX, event.clientY)?.startOffset ?? null;
}

function onPointer(event: MouseEvent) {
  clickedAt = props.value ? caretAt(event) : null;
}

async function onState(state: string) {
  if (state !== "edit") return;
  const at = clickedAt;
  clickedAt = null;
  await nextTick();
  await nextTick();
  const input = area.value?.$el.querySelector("input");
  if (!input) return;
  if (props.editValue !== undefined) input.select();
  else {
    const end = input.value.length;
    const offset = Math.min(at ?? end, end);
    input.setSelectionRange(offset, offset);
  }
}

function submit(raw: string | null | undefined) {
  const value = (raw ?? "").trim();
  if ((value || props.clearable) && value !== start.value) emit("save", value);
}
</script>

<template>
  <EditableRoot
    v-slot="{ isEditing }"
    as="span"
    :model-value="start"
    :placeholder="placeholder ?? ''"
    :disabled="disabled"
    :activation-mode="disabled ? 'none' : 'focus'"
    submit-mode="both"
    class="ui-inline-text"
    @submit="submit"
    @update:state="onState"
  >
    <EditableArea
      ref="area"
      as="span"
      class="ui-inline-text-box"
      :class="{ editing: isEditing, disabled, empty: !value }"
    >
      <EditablePreview class="ui-inline-text-preview" @pointerdown="onPointer">{{
        value || placeholder
      }}</EditablePreview>
      <EditableInput class="ui-inline-text-input" :aria-label="label ?? placeholder" />
    </EditableArea>
  </EditableRoot>
</template>

<style>
/* Unscoped: the classes sit on Reka's elements. */
/* The value's box: set out around the text by the inline padding, so the
   soft fill under the pointer (and while typing) does not move it. */
.ui-inline-text {
  display: inline-flex;
  min-width: 0;
  max-width: calc(100% + 2 * var(--inline-pad-x));
  margin: calc(-1 * var(--inline-pad-y)) calc(-1 * var(--inline-pad-x));
  vertical-align: bottom;
}
.ui-inline-text-box {
  display: inline-flex;
  min-width: 0;
  max-width: 100%;
  padding: var(--inline-pad-y) var(--inline-pad-x);
  border-radius: var(--radius);
  cursor: text;
}
.ui-inline-text-box:not(.disabled):hover {
  background: var(--inline-hover);
  box-shadow: var(--inline-hover-frame);
}
.ui-inline-text-box.editing {
  background: var(--inline-edit);
  box-shadow: var(--inline-hover-frame);
}
.ui-inline-text-box.disabled {
  cursor: default;
}
.ui-inline-text-preview,
.ui-inline-text-preview:focus-visible,
.ui-inline-text-input:focus-visible {
  outline: none;
}
.ui-inline-text-preview {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  outline: none;
}
.ui-inline-text-box.empty .ui-inline-text-preview {
  color: var(--muted);
}
/* The field is the text: same font, no frame, fill or padding of its own,
   as wide as what is typed. */
.ui-inline-text-input {
  field-sizing: content;
  min-width: 2ch;
  max-width: 100%;
  margin: 0;
  padding: 0;
  border: 0;
  outline: none;
  background: none;
  color: inherit;
  font: inherit;
  line-height: inherit;
  letter-spacing: inherit;
  text-align: inherit;
}
.ui-inline-text-input::placeholder {
  color: var(--muted);
}
</style>
