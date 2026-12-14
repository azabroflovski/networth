<script setup lang="ts">
import { PhPlus } from "@phosphor-icons/vue";
import { onMounted, onUnmounted } from "vue";
import UiList from "./UiList.vue";
import UiListItem from "./UiListItem.vue";

// A page's way to add one more, as the first card of its list: a + in a
// circle and what it adds. An empty page has it too, with `hint` under it,
// one quiet sentence on what will be here. N (Т on a Russian layout)
// presses it from anywhere outside a field: one on a page.
defineProps<{ title: string; hint?: string }>();
const emit = defineEmits<{ click: [] }>();

function onKey(event: KeyboardEvent) {
  if (event.key !== "n" && event.key !== "т") return;
  if (event.metaKey || event.ctrlKey || event.altKey || event.defaultPrevented) return;
  if ((event.target as HTMLElement).closest("input, textarea, [contenteditable], [role=dialog]"))
    return;
  event.preventDefault();
  emit("click");
}
onMounted(() => window.addEventListener("keydown", onKey));
onUnmounted(() => window.removeEventListener("keydown", onKey));
</script>

<template>
  <div class="ui-add-card">
    <UiList>
      <UiListItem button :icon="PhPlus" :title="title" @click="emit('click')" />
    </UiList>
    <p v-if="hint" class="hint">{{ hint }}</p>
  </div>
</template>

<style scoped>
.hint {
  max-width: 520px;
  margin: var(--space-3) 0 0;
  padding: 0 var(--space-4);
  color: var(--muted);
}
</style>
