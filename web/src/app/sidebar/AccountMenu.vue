<script setup lang="ts">
import {
  PhCaretUpDown,
  PhPaintBrush,
  PhPlus,
  PhSignOut,
  PhTranslate,
  PhUserCircle,
} from "@phosphor-icons/vue";
import { computed } from "vue";
import { useRoute, useRouter } from "vue-router";
import { LANGUAGES, locale, t } from "@/lib/i18n";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import { logout, selectWorkspace, session, setLanguage, workspace } from "../session";
import { THEMES, theme } from "../theme";

// At the sidebar's foot, across it: where one is and who one is, the
// workspace's first letter in a square, its name over the person's, ⇅ at
// the end; the menu opens upwards (`compact`: the square alone, a phone's
// top bar, opening down). The settings are a row of their own above it. Its
// menu: the workspace's settings, the account (the profile, the theme, the
// language), the workspaces to switch to or a new one, signing out.
defineProps<{ compact?: boolean }>();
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
  <UiMenu :items="menu" :side="compact ? 'bottom' : 'top'" :align="compact ? 'end' : 'start'">
    <template #trigger>
      <button type="button" class="account" :class="{ compact }" :aria-label="session.user?.name">
        <span class="mark" aria-hidden="true">{{ initial }}</span>
        <template v-if="!compact">
          <span class="who">
            <span class="where">{{ workspace?.name }}</span>
            <span class="name">{{ session.user?.name }}</span>
          </span>
          <PhCaretUpDown class="caret" />
        </template>
      </button>
    </template>
  </UiMenu>
</template>

<style scoped>
.account {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  width: 100%;
  min-height: 56px;
  padding: 0 var(--space-3) 0 var(--space-2);
  border: 0;
  border-radius: var(--radius-lg);
  background: none;
  color: var(--fg);
  font: inherit;
  font-weight: 500;
  cursor: pointer;
}
.account.compact {
  width: auto;
  min-height: var(--btn-h);
  padding: 0 4px;
}
.account:hover,
.account[data-state="open"] {
  background: var(--hover);
}
.mark {
  display: grid;
  flex: none;
  place-items: center;
  width: 36px;
  height: 36px;
  border-radius: var(--radius);
  background: var(--fg);
  color: var(--bg);
  font-weight: 600;
}
.compact .mark {
  width: 28px;
  height: 28px;
}
.who {
  display: flex;
  flex: 1;
  flex-direction: column;
  min-width: 0;
  line-height: 1.3;
  text-align: left;
}
.where,
.name {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.name {
  color: var(--muted);
  font-size: var(--text-meta);
  font-weight: 400;
}
.caret {
  flex: none;
  color: var(--muted);
}
</style>
