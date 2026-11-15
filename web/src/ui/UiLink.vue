<script setup lang="ts">
import { PhArrowRight } from "@phosphor-icons/vue";
import type { RouteLocationRaw } from "vue-router";
import { RouterLink } from "vue-router";

// A way on from what is said, in the accent: to another page (`to`), with an
// arrow when it leaves this one ("Отчёт →"), or an action in place (a click).
defineProps<{ to?: RouteLocationRaw; arrow?: boolean }>();
const emit = defineEmits<{ click: [] }>();
</script>

<template>
  <RouterLink v-if="to" :to="to" class="ui-link">
    <slot /><PhArrowRight v-if="arrow" :size="12" />
  </RouterLink>
  <button v-else type="button" class="ui-link" @click="emit('click')">
    <slot /><PhArrowRight v-if="arrow" :size="12" />
  </button>
</template>

<style scoped>
.ui-link {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  padding: 0;
  border: 0;
  background: none;
  color: var(--accent);
  font: inherit;
  text-decoration: none;
  cursor: pointer;
}
.ui-link:hover {
  text-decoration: underline;
}
</style>
