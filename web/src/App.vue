<script setup lang="ts">
import { ref, watch } from "vue";
import { useRoute } from "vue-router";
import AppSidebar from "./AppSidebar.vue";
import ConfirmDialog from "./ConfirmDialog.vue";
import SettingsDialog from "./settings/SettingsDialog.vue";
import { loadWorkspace } from "./data";
import { t } from "./i18n";
import { notice, noticeAction, noticeKind, runNoticeAction, showError } from "./notice";
import { session } from "./session";

const route = useRoute();
const loaded = ref<string | null>(null);

watch(
  () => session.workspaceId,
  async (id) => {
    if (!id) return;
    try {
      await loadWorkspace();
      loaded.value = id;
    } catch (e) {
      showError(e, (code) => t("error.load", { code }));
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
      <RouterView v-if="loaded === session.workspaceId" />
    </main>
    <SettingsDialog v-if="loaded === session.workspaceId" />
  </div>
  <div v-if="notice" class="notice" :class="noticeKind" role="alert">
    <span>{{ notice }}</span>
    <button v-if="noticeAction" type="button" @click="runNoticeAction">
      {{ noticeAction.label }}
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
/* Above everything, open dialogs too. */
.notice {
  position: fixed;
  right: var(--space-5);
  bottom: var(--space-5);
  z-index: 60;
  max-width: 360px;
  padding: var(--space-2) var(--space-4);
  border-radius: var(--radius);
  background: var(--danger);
  color: var(--danger-fg);
}
.notice.info {
  background: var(--fg);
  color: var(--bg);
}
.notice {
  display: flex;
  align-items: center;
  gap: var(--space-3);
}
.notice button {
  padding: 0;
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  font-weight: 600;
  text-decoration: underline;
  cursor: pointer;
}
</style>
