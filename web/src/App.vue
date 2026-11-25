<script setup lang="ts">
import { PhList, PhMagnifyingGlass, PhWarningCircle, PhX } from "@phosphor-icons/vue";
import { computed, onMounted, onUnmounted, ref, watch } from "vue";
import { failedToLoad, notice, noticeAction, noticeKind, runNoticeAction } from "@/app/notice";
import { useRoute, useRouter } from "vue-router";
import { t } from "@/lib/i18n";
import NewAccountDialog, { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import AppSidebar from "@/app/AppSidebar.vue";
import CommandPalette from "@/command/CommandPalette.vue";
import ConfirmDialog from "@/ui/ConfirmDialog.vue";
import SettingsDialog from "./settings/SettingsDialog.vue";
import UiLoading from "./ui/UiLoading.vue";
import { loadWorkspace } from "@/workspace/load";
import { store } from "@/workspace/store";
import { palette } from "@/command/palette";
import { session, workspace } from "@/app/session";

const route = useRoute();
const router = useRouter();
const ready = computed(() => store.loaded === session.workspaceId);

// In a narrow window the sidebar is a drawer over the page, opened from the
// bar on top; going anywhere closes it.
const drawer = ref(false);
watch(
  () => route.fullPath,
  () => (drawer.value = false),
);
const closeOnEsc = (event: KeyboardEvent) => event.key === "Escape" && (drawer.value = false);
onMounted(() => window.addEventListener("keydown", closeOnEsc));
onUnmounted(() => window.removeEventListener("keydown", closeOnEsc));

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
  <RouterView v-if="route.meta.public || route.meta.open || (route.meta.bare && session.user)" />
  <div v-else-if="session.user" class="app">
    <header class="topbar">
      <button
        type="button"
        class="topbar-button"
        :aria-label="t('nav.menu')"
        @click="drawer = true"
      >
        <PhList />
      </button>
      <span class="topbar-name">{{ workspace?.name }}</span>
      <button
        type="button"
        class="topbar-button"
        :aria-label="t('palette.find')"
        @click="palette.open = true"
      >
        <PhMagnifyingGlass />
      </button>
    </header>
    <AppSidebar :class="{ open: drawer }" />
    <div v-if="drawer" class="scrim" @click="drawer = false" />
    <main class="content">
      <RouterView v-if="ready" />
      <UiLoading v-else />
    </main>
    <SettingsDialog v-if="ready" />
    <NewAccountDialog
      v-model:open="newAccountDialog.open"
      @created="(a) => router.push({ name: 'account', params: { id: a.id } })"
    />
    <CommandPalette v-if="ready" />
  </div>
  <div v-if="notice" class="notice" role="alert">
    <PhWarningCircle v-if="noticeKind === 'error'" class="notice-icon" weight="fill" />
    <span class="notice-text">{{ notice }}</span>
    <button
      v-if="noticeAction"
      type="button"
      class="notice-action ui-action"
      @click="runNoticeAction"
    >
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
  grid-template-columns: 232px minmax(0, 1fr);
  min-height: 100vh;
}
.content {
  width: 100%;
  max-width: 1040px;
  margin-inline: auto;
  padding: var(--space-5) var(--space-6) var(--space-6);
  container-type: inline-size;
}
.topbar {
  display: none;
}
/* Narrow: no room for the sidebar beside the page. Under the dialogs. */
@media (max-width: 899px) {
  .app {
    grid-template-columns: minmax(0, 1fr);
    grid-template-rows: auto 1fr;
  }
  .topbar {
    position: sticky;
    top: 0;
    z-index: 10;
    display: flex;
    align-items: center;
    gap: var(--space-2);
    height: 48px;
    padding: 0 var(--space-2);
    border-bottom: 1px solid var(--rule);
    background: var(--bg);
  }
  .topbar-name {
    flex: 1;
    min-width: 0;
    overflow: hidden;
    font-weight: 600;
    text-overflow: ellipsis;
    white-space: nowrap;
  }
  .topbar-button {
    display: grid;
    flex: none;
    place-items: center;
    width: 36px;
    height: 36px;
    border: 0;
    border-radius: var(--radius);
    background: none;
    color: inherit;
    font-size: 20px;
    cursor: pointer;
  }
  .topbar-button:hover {
    background: var(--hover);
  }
  .sidebar {
    position: fixed;
    top: 0;
    left: 0;
    z-index: 19;
    display: none;
    width: min(300px, 85vw);
    background: var(--raised);
  }
  .sidebar.open {
    display: flex;
  }
  .scrim {
    position: fixed;
    inset: 0;
    z-index: 18;
    background: rgb(0 0 0 / 0.28);
  }
  .content {
    padding: var(--space-4) var(--space-4) var(--space-6);
  }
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
