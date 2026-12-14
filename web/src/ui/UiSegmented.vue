<script setup lang="ts" generic="T extends string">
// A switch between a few answers to one question: "Мне должны | Я должен",
// an operation's kind.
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
  padding: var(--space-1) var(--space-3);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  font: inherit;
  cursor: pointer;
}
button:hover {
  color: var(--fg);
}
/* Chosen by its ground, not its weight: the words keep their width. */
button.on {
  background: var(--raised);
  color: var(--fg);
}
</style>
