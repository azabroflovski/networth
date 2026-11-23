<script setup lang="ts">
import { computed } from "vue";

// What a chart says of the point under the pointer: the amount first, the
// rest quieter. It sits beside `x`, and to its left past the middle so it
// stays inside the chart.
const props = defineProps<{ x: number; width: number; top?: number; gap?: number }>();
const flip = computed(() => props.x > props.width / 2);
const offset = computed(() => props.gap ?? 8);
</script>

<template>
  <div
    class="chart-tip"
    :style="{
      left: `${x}px`,
      top: `${top ?? 0}px`,
      translate: flip ? `calc(-100% - ${offset}px) 0` : `${offset}px 0`,
    }"
  >
    <slot />
  </div>
</template>

<style scoped>
.chart-tip {
  position: absolute;
  display: flex;
  flex-direction: column;
  gap: 2px;
  padding: var(--space-1) var(--space-2);
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  font-size: var(--text-sm);
  white-space: nowrap;
  pointer-events: none;
  box-shadow: var(--surface-shadow);
}
.chart-tip :deep(.money) {
  font-weight: 600;
}
.chart-tip :deep(span) {
  color: var(--muted);
}
</style>
