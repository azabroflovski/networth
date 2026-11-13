<script setup lang="ts">
import { computed, ref } from "vue";

// The inline way to confirm what is not undone on the spot: the first press
// arms the button (its text asks "sure?"), the second does it; leaving the
// button or Escape disarms. Behaviour only: the slot renders the button in
// its place's own look, binding `bind` and reading `armed`.
const emit = defineEmits<{ confirm: [] }>();
const armed = ref(false);

function press() {
  if (!armed.value) {
    armed.value = true;
    return;
  }
  armed.value = false;
  emit("confirm");
}

const bind = computed(() => ({
  class: { armed: armed.value },
  onClick: press,
  onBlur: () => (armed.value = false),
  onKeydown: (event: KeyboardEvent) => {
    if (event.key === "Escape") armed.value = false;
  },
}));
</script>

<template>
  <slot :armed="armed" :bind="bind" />
</template>
