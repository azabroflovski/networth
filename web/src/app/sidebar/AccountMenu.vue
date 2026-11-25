<script setup lang="ts">
import { PhPaintBrush, PhPlus, PhSignOut, PhTranslate, PhUserCircle } from "@phosphor-icons/vue";
import { computed } from "vue";
import { useRoute, useRouter } from "vue-router";
import { LANGUAGES, locale, t } from "@/lib/i18n";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import { logout, selectWorkspace, session, setLanguage, workspace } from "../session";
import { THEMES, theme } from "../theme";
import SidebarSwitcher from "./SidebarSwitcher.vue";

// At the sidebar's foot: where one is and who one is, the workspace's first
// letter in a square, its name over the person's. Its menu, in two parts
// under their headings: the account (the profile, the theme, the language), the workspaces to switch to or a new
// one, signing out.
const route = useRoute();
const router = useRouter();

const initial = computed(() => workspace.value?.name.trim().charAt(0).toUpperCase() ?? "");

async function signOut() {
  await logout();
  router.push({ name: "login" });
}

const menu = computed<MenuItem[]>(() => [
  { heading: t("settings.group.account") },
  {
    label: t("profile.title"),
    icon: PhUserCircle,
    select: () => router.push({ query: { ...route.query, settings: "profile" } }),
  },
  {
    label: t("appearance.theme"),
    icon: PhPaintBrush,
    value: t(`appearance.theme.${theme.value}`),
    items: THEMES.map((value) => ({
      label: t(`appearance.theme.${value}`),
      checked: theme.value === value,
      select: () => (theme.value = value),
    })),
  },
  {
    label: t("profile.language"),
    icon: PhTranslate,
    value: LANGUAGES.find((l) => l.value === locale.value)?.label,
    items: LANGUAGES.map((l) => ({
      label: l.label,
      checked: locale.value === l.value,
      select: () => setLanguage(l.value),
    })),
  },
  "separator",
  { heading: t("workspace.list") },
  ...session.workspaces.map((w) => ({
    label: w.name,
    checked: w.id === session.workspaceId,
    select: () => {
      if (w.id === session.workspaceId) return;
      selectWorkspace(w.id);
      router.push({ name: "home" });
    },
  })),
  {
    label: t("workspace.new"),
    icon: PhPlus,
    select: () => router.push({ name: "welcome", query: { new: "1" } }),
  },
  "separator",
  { label: t("auth.logout"), icon: PhSignOut, select: signOut },
]);
</script>

<template>
  <UiMenu :items="menu" side="top">
    <template #trigger>
      <SidebarSwitcher class="account">
        <span class="mark" aria-hidden="true">{{ initial }}</span>
        <span class="who">
          <span class="where">{{ workspace?.name }}</span>
          <span class="name">{{ session.user?.name }}</span>
        </span>
      </SidebarSwitcher>
    </template>
  </UiMenu>
</template>

<style scoped>
.account {
  min-height: 52px;
}
.mark {
  display: grid;
  flex: none;
  place-items: center;
  width: 32px;
  height: 32px;
  border-radius: var(--radius);
  background: var(--fg);
  color: var(--bg);
  font-weight: 600;
}
.who {
  display: flex;
  flex: 1;
  flex-direction: column;
  min-width: 0;
  line-height: 1.3;
}
.where,
.name {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.where {
  font-weight: 500;
}
.name {
  color: var(--muted);
  font-size: var(--text-meta);
}
</style>
