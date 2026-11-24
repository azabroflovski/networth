<script setup lang="ts">
import { PinInputInput, PinInputRoot } from "reka-ui";
import { computed } from "vue";

// A code of `length` digits, a cell for each: typed one by one, pasted whole,
// or offered by the phone from a message (one-time-code). The model is the
// code as a string ("042917"); `complete` once every cell has its digit.
const props = withDefaults(
  defineProps<{ length?: number; invalid?: boolean; disabled?: boolean }>(),
  { length: 6 },
);
const model = defineModel<string>({ default: "" });
const emit = defineEmits<{ complete: [code: string] }>();

const digits = computed({
  get: () => [...model.value].map(Number),
  set: (value: (number | undefined)[]) => {
    model.value = value.filter((d) => Number.isInteger(d)).join("");
  },
});
</script>

<template>
  <PinInputRoot
    v-model="digits"
    type="number"
    otp
    :disabled="disabled"
    class="ui-pin"
    :data-invalid="invalid || undefined"
    @complete="(value: (number | undefined)[]) => emit('complete', value.join(''))"
  >
    <PinInputInput
      v-for="(_, index) in props.length"
      :key="index"
      :index="index"
      class="ui-pin-cell"
    />
  </PinInputRoot>
</template>

<style scoped>
.ui-pin {
  display: flex;
  gap: var(--space-2);
}
/* Each cell a field of its own, as the others: filled, the ring on focus;
   together as wide as the column, as the button under them. */
.ui-pin-cell {
  flex: 1;
  min-width: 0;
  height: calc(var(--control-h) + var(--space-3));
  padding: 0;
  border: 1px solid transparent;
  border-radius: var(--radius);
  background: var(--field);
  color: var(--fg);
  font: inherit;
  font-size: var(--text-lg);
  font-variant-numeric: tabular-nums;
  text-align: center;
}
.ui-pin-cell:hover {
  background: var(--field-hover);
}
.ui-pin-cell:focus {
  outline: var(--ring-width) solid var(--ring);
  outline-offset: var(--ring-offset);
}
.ui-pin[data-invalid] .ui-pin-cell {
  border-color: var(--danger);
}
</style>
