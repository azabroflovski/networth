<script setup lang="ts">
import { PhArrowRight } from "@phosphor-icons/vue";

// What an empty place says. By default it is the place itself, nothing there
// yet: a dashed frame where the content will be, saying what it will be, and
// its one way to begin (the slot). A `line` is empty here but not everywhere,
// and where to look instead (`action`).
defineProps<{ title: string; text?: string; line?: boolean; action?: string }>();
const emit = defineEmits<{ action: [] }>();
</script>

<template>
  <p v-if="line" class="ui-empty-line">
    {{ title }}
    <button v-if="action" type="button" @click="emit('action')">
      {{ action }} <PhArrowRight :size="12" />
    </button>
  </p>
  <section v-else class="ui-empty-place">
    <h2>{{ title }}</h2>
    <p v-if="text">{{ text }}</p>
    <div v-if="$slots.default" class="actions"><slot /></div>
  </section>
</template>

<style scoped>
.ui-empty-place {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
  padding: var(--space-5);
  border: 1px dashed var(--rule-strong);
  border-radius: var(--radius);
}
h2 {
  margin: 0;
  color: var(--fg);
  font-size: var(--text);
  font-weight: 600;
}
p {
  max-width: 520px;
  margin: 0;
  color: var(--muted);
}
.actions {
  display: flex;
  gap: var(--space-2);
  margin-top: var(--space-3);
}
.ui-empty-line button {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  margin-left: var(--space-1);
  padding: 0;
  border: 0;
  background: none;
  color: var(--fg);
  font: inherit;
  cursor: pointer;
}
.ui-empty-line button:hover {
  text-decoration: underline;
}
</style>
