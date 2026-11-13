<script setup lang="ts" generic="T extends string">
// A small switch between a few views of the same thing: "month | year".
defineProps<{ options: { value: T; label: string }[] }>();
const model = defineModel<T>({ required: true });
</script>

<template>
  <span class="segmented" role="radiogroup">
    <button
      v-for="option in options"
      :key="option.value"
      type="button"
      role="radio"
      :aria-checked="model === option.value"
      :class="{ on: model === option.value }"
      @click="model = option.value"
    >
      {{ option.label }}
    </button>
  </span>
</template>

<style scoped>
.segmented {
  display: inline-flex;
  padding: 2px;
  border-radius: var(--radius);
  background: var(--hover);
}
button {
  padding: 2px var(--space-2);
  border: 0;
  border-radius: 3px;
  background: none;
  color: var(--muted);
  font: inherit;
  font-size: var(--text-sm);
  cursor: pointer;
}
button:hover {
  color: var(--fg);
}
button.on {
  background: var(--bg);
  color: var(--fg);
}
</style>
