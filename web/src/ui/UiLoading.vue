<script setup lang="ts">
import { onMounted, onUnmounted, ref } from "vue";

// Where a page's story will be, while it loads: a few quiet lines. Shown only
// when the wait is long enough to notice, so a quick load doesn't flicker.
const shown = ref(false);
let timer: ReturnType<typeof setTimeout> | undefined;
onMounted(() => (timer = setTimeout(() => (shown.value = true), 300)));
onUnmounted(() => clearTimeout(timer));
</script>

<template>
  <div class="ui-loading" role="status" :aria-busy="true">
    <template v-if="shown">
      <span style="width: 32%" />
      <span style="width: 64%" />
      <span style="width: 48%" />
    </template>
  </div>
</template>

<style scoped>
.ui-loading {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
  padding: var(--space-3) 0;
}
span {
  height: 12px;
  border-radius: var(--radius);
  background: var(--hover-strong);
}
span:first-child {
  height: 20px;
}
</style>
