<script setup lang="ts">
import { computed, ref, useAttrs } from "vue";

// variant: filled, a form's field; outline, a control on the page's ground
// among a toolbar's (the search over a list). size: md, or sm in a list's
// row. The icon slot goes before the text (a magnifier). inline: the field a
// value edited in place opens into, in the value's own box (--inline-pad-*),
// so the row keeps still.
withDefaults(
  defineProps<{
    invalid?: boolean;
    inline?: boolean;
    variant?: "filled" | "outline";
    size?: "sm" | "md";
  }>(),
  { variant: "filled", size: "md" },
);
const model = defineModel<string>({ default: "" });

// With an icon, class and style place the box; the rest reach the input.
defineOptions({ inheritAttrs: false });
const attrs = useAttrs();
const own = computed(() => {
  const { class: _c, style: _s, ...rest } = attrs;
  return rest;
});
const input = ref<HTMLInputElement>();
defineExpose({ focus: () => input.value?.focus() });
</script>

<template>
  <label
    v-if="$slots.icon"
    class="field with-icon"
    :class="[variant, size, attrs.class]"
    :style="attrs.style as string"
  >
    <span class="icon"><slot name="icon" /></span>
    <input
      ref="input"
      v-model="model"
      class="bare"
      :aria-invalid="invalid || undefined"
      v-bind="own"
    />
  </label>
  <input
    v-else
    ref="input"
    v-model="model"
    class="field"
    :class="[variant, size, { inline }]"
    :aria-invalid="invalid || undefined"
    v-bind="attrs"
  />
</template>

<style scoped>
.field {
  width: 100%;
  min-width: 0;
  height: var(--control-h);
  padding: 0 var(--space-2);
  border: 1px solid transparent;
  border-radius: var(--radius);
  background: var(--field);
}
.field:hover {
  background: var(--field-hover);
}
.field:focus,
.field:focus-within {
  background: var(--field-focus);
  outline: var(--ring-width) solid var(--ring);
  outline-offset: var(--ring-offset);
}
.field[aria-invalid] {
  border-color: var(--danger);
}
.outline,
.outline:hover,
.outline:focus,
.outline:focus-within {
  border: var(--control-border);
  background: none;
}
.sm {
  height: var(--control-h-sm);
}
.with-icon {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  color: var(--muted);
}
.icon {
  display: inline-flex;
  flex: none;
}
.bare {
  flex: 1;
  min-width: 0;
  height: 100%;
  padding: 0;
  border: 0;
  outline: none;
  background: none;
  color: var(--fg);
  font: inherit;
}
.bare::-webkit-search-cancel-button {
  display: none;
}
.field.inline {
  height: auto;
  margin: calc(-1 * var(--inline-pad-y)) calc(-1 * var(--inline-pad-x));
  padding: var(--inline-pad-y) var(--inline-pad-x);
  width: auto;
  field-sizing: content;
  min-width: var(--inline-min-w);
  max-width: calc(100% + 2 * var(--inline-pad-x));
  font: inherit;
  line-height: inherit;
}
.field::placeholder,
.bare::placeholder {
  color: var(--muted);
}
</style>
