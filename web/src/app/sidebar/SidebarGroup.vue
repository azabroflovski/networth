<script setup lang="ts">
import { PhPlus } from "@phosphor-icons/vue";

// A group of the sidebar under its label, a + to add one more by it.
defineProps<{ title: string; addLabel: string }>();
const emit = defineEmits<{ add: [] }>();
</script>

<template>
  <section>
    <div class="head">
      <h2 class="title">{{ title }}</h2>
      <button
        type="button"
        class="add"
        v-tip="addLabel"
        :aria-label="addLabel"
        @click="emit('add')"
      >
        <PhPlus />
      </button>
    </div>
    <slot />
  </section>
</template>

<style scoped>
.head {
  display: flex;
  align-items: center;
  margin-bottom: 2px;
}
/* A section's label, as labels over columns: small capitals set apart. */
.title {
  flex: 1;
  margin: 0;
  padding: 2px var(--space-2);
  color: var(--muted);
  font-size: var(--text-xs);
  font-weight: 500;
  letter-spacing: var(--tracking-caps);
  text-transform: uppercase;
}
.add {
  display: inline-grid;
  place-items: center;
  width: 22px;
  height: 22px;
  padding: 0;
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  cursor: pointer;
}
.add:hover {
  color: var(--fg);
  background: var(--hover);
}
</style>
