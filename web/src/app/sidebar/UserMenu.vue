<script setup lang="ts">
import { PhPaintBrush, PhSignOut, PhTranslate, PhUserCircle } from "@phosphor-icons/vue";
import { computed } from "vue";
import { useRoute, useRouter } from "vue-router";
import { LANGUAGES, locale, t } from "@/lib/i18n";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import { logout, session, setLanguage } from "../session";
import { THEMES, theme } from "../theme";
import SidebarSwitcher from "./SidebarSwitcher.vue";

// The person signed in, at the sidebar's foot: the profile, the theme and
// the language at hand, signing out.
const route = useRoute();
const router = useRouter();

async function signOut() {
  await logout();
  router.push({ name: "login" });
}

const menu = computed<MenuItem[]>(() => [
  { heading: session.user?.email ?? "" },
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
  { label: t("auth.logout"), icon: PhSignOut, select: signOut },
]);
</script>

<template>
  <UiMenu :items="menu" side="top">
    <template #trigger>
      <SidebarSwitcher class="user">
        <PhUserCircle class="icon" />
        <span class="name">{{ session.user?.name }}</span>
      </SidebarSwitcher>
    </template>
  </UiMenu>
</template>

<style scoped>
.user {
  color: var(--muted);
}
.user:hover {
  color: var(--fg);
}
.icon {
  flex: none;
}
.name {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
</style>
