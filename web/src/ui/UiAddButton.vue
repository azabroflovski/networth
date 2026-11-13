<script setup lang="ts">
import { PhPlus } from "@phosphor-icons/vue";
import { onMounted, onUnmounted } from "vue";
import { t } from "@/i18n";
import UiButton from "./UiButton.vue";

// The page's main "add" action; N (Т on a Russian layout) presses it from
// anywhere outside a field.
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
  <UiButton variant="primary" @click="emit('click')">
    <PhPlus /> {{ t("action.add") }} <kbd>N</kbd>
  </UiButton>
</template>
