<script setup lang="ts">
import { PhWarningCircle, PhX } from "@phosphor-icons/vue";
import { computed, watch } from "vue";
import { failedToLoad, notice, noticeAction, noticeKind, runNoticeAction } from "@/notice";
import { useRoute } from "vue-router";
import { t } from "./i18n";
import AppSidebar from "./AppSidebar.vue";
import CommandPalette from "./CommandPalette.vue";
import ConfirmDialog from "./ConfirmDialog.vue";
import SettingsDialog from "./settings/SettingsDialog.vue";
import UiLoading from "./ui/UiLoading.vue";
import { loadWorkspace, store } from "./data";
import { session } from "./session";

const route = useRoute();
const ready = computed(() => store.loaded === session.workspaceId);

watch(
  () => session.workspaceId,
  async (id) => {
    if (!id) return;
    try {
      await loadWorkspace();
    } catch (e) {
      failedToLoad(e);
    }
  },
  { immediate: true },
);
</script>

<template>
  <RouterView v-if="route.meta.public || (route.meta.bare && session.user)" />
  <div v-else-if="session.user" class="app">
    <AppSidebar />
    <main class="content">
      <RouterView v-if="ready" />
      <UiLoading v-else />
    </main>
    <SettingsDialog v-if="ready" />
    <CommandPalette v-if="ready" />
  </div>
  <div v-if="notice" class="notice" role="alert">
    <PhWarningCircle v-if="noticeKind === 'error'" class="notice-icon" weight="fill" />
    <span class="notice-text">{{ notice }}</span>
    <button v-if="noticeAction" type="button" class="notice-action" @click="runNoticeAction">
      {{ noticeAction.label }}
    </button>
    <button type="button" class="notice-close" v-tip="t('dialog.close')" @click="notice = null">
      <PhX />
    </button>
  </div>
  <ConfirmDialog />
</template>

<style scoped>
.app {
  display: grid;
  grid-template-columns: 240px minmax(0, 1fr);
  min-height: 100vh;
}
.content {
  width: 100%;
  max-width: 1040px;
  margin-inline: auto;
  padding: var(--space-5) var(--space-6) var(--space-6);
}
/* Above everything, open dialogs too. One look for news and failures; a
   failure says so with its mark. */
.notice {
  position: fixed;
  right: var(--space-5);
  bottom: var(--space-5);
  z-index: 60;
  display: flex;
  align-items: center;
  gap: var(--space-2);
  max-width: 420px;
  padding: var(--space-2) var(--space-2) var(--space-2) var(--space-3);
  border-radius: var(--radius);
  background: var(--fg);
  color: var(--bg);
}
.notice-icon {
  flex: none;
  width: 18px;
  height: 18px;
  color: var(--danger);
}
.notice-text {
  flex: 1;
}
.notice button {
  flex: none;
  padding: 0;
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.notice-action {
  font-weight: 600;
  text-decoration: underline;
}
.notice-close {
  display: grid;
  place-items: center;
  width: 22px;
  height: 22px;
  border-radius: var(--radius);
  opacity: 0.6;
}
.notice-close:hover {
  opacity: 1;
}
</style>
