<script setup lang="ts">
import UiButton from "@/ui/UiButton.vue";
import { PhPlus } from "@phosphor-icons/vue";

// A group of the sidebar under its label, a + to add one more by it.
defineProps<{ title: string; addLabel: string }>();
const emit = defineEmits<{ add: [] }>();
</script>

<template>
  <section>
    <div class="head">
      <h2 class="title">{{ title }}</h2>
      <UiButton icon size="sm" v-tip="addLabel" :aria-label="addLabel" @click="emit('add')">
        <PhPlus />
      </UiButton>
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
/* A section's label, as labels over columns: small and quiet. */
.title {
  flex: 1;
  margin: 0;
  padding: 2px var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 500;
}
</style>
