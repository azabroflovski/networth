<script setup lang="ts">
import { PhPlus } from "@phosphor-icons/vue";
import { onMounted, onUnmounted } from "vue";
import { t } from "@/lib/i18n";
import UiButton from "./UiButton.vue";

// The page's main "add" action, named for what it adds; N (Т on a Russian
// layout) presses it from anywhere outside a field. One on a page: an empty
// page has it in its empty place instead of the header. `link`: quiet, in
// the accent, in a line of text (an account's period line), its key told on
// hover rather than shown.
// `collapse`: in a page's header, only the + on a narrow screen.
defineProps<{ label?: string; link?: boolean; collapse?: boolean }>();
const emit = defineEmits<{ click: [] }>();

function onKey(event: KeyboardEvent) {
  if (event.key !== "n" && event.key !== "т") return;
  if (event.metaKey || event.ctrlKey || event.altKey) return;
  if ((event.target as HTMLElement).closest("input, textarea, [contenteditable]")) return;
  event.preventDefault();
  emit("click");
}
onMounted(() => window.addEventListener("keydown", onKey));
onUnmounted(() => window.removeEventListener("keydown", onKey));
</script>

<template>
  <button
    v-if="link"
    v-tip="t('action.key', { key: 'N' })"
    type="button"
    class="add-link"
    @click="emit('click')"
  >
    <PhPlus /> {{ label ?? t("action.add") }}
  </button>
  <UiButton
    v-else
    variant="primary"
    :class="{ collapse }"
    :aria-label="label ?? t('action.add')"
    @click="emit('click')"
  >
    <PhPlus /> <span class="label">{{ label ?? t("action.add") }}</span> <kbd>N</kbd>
  </UiButton>
</template>

<style scoped>
.add-link {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  padding: 0;
  border: 0;
  background: none;
  color: var(--accent);
  font: inherit;
  cursor: pointer;
}
.add-link:hover {
  text-decoration: underline;
}
@container (max-width: 640px) {
  .collapse .label,
  .collapse kbd {
    display: none;
  }
}
</style>
