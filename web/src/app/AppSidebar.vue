<script setup lang="ts">
import { PhGear, PhMagnifyingGlass } from "@phosphor-icons/vue";
import { computed } from "vue";
import { RouterLink, useRoute } from "vue-router";
import { palette, paletteKeys } from "@/command/palette";
import { t } from "@/lib/i18n";
import { dueNow } from "@/recurring/due";
import { store } from "@/workspace/store";
import { PAGES } from "./pages";
import { session } from "./session";
import Invitations from "./sidebar/Invitations.vue";
import AccountMenu from "./sidebar/AccountMenu.vue";
import AppLogo from "./AppLogo.vue";
import StartGuide from "./StartGuide.vue";

// Only the way around: the app's logo, the pages as large rows with an icon,
// and at the foot what is at hand anywhere (search, settings) and where and
// who one is (the workspace and the person, one menu).
// No figures here: balances and debts live on their pages.
const route = useRoute();
const dueCount = computed(() => dueNow().length);

// The pages of the sidebar: the home page's sections are reached from it.
const pages = PAGES.filter((page) => !("section" in page));
const isCurrent = (page: (typeof PAGES)[number]) =>
  route.name === page.name || ("also" in page && page.also.some((n) => n === route.name));
</script>

<template>
  <aside class="sidebar">
    <RouterLink :to="{ name: 'home' }" class="brand" :aria-label="t('nav.home')">
      <AppLogo />
    </RouterLink>

    <nav class="nav">
      <RouterLink
        v-for="page in pages"
        :key="page.name"
        :to="{ name: page.name }"
        class="item"
        :class="{ current: isCurrent(page) }"
      >
        <component :is="page.icon" class="icon" />
        <span class="label">{{ t("short" in page ? page.short : page.label) }}</span>
        <span v-if="page.name === 'recurring' && dueCount" class="count">{{ dueCount }}</span>
      </RouterLink>
    </nav>

    <Invitations />

    <footer class="footer">
      <StartGuide v-if="store.loaded === session.workspaceId" />
      <div class="tools">
        <button type="button" class="item quiet" @click="palette.open = true">
          <PhMagnifyingGlass class="icon" />
          <span class="label">{{ t("palette.find") }}</span>
          <kbd>{{ paletteKeys }}</kbd>
        </button>
        <RouterLink :to="{ query: { ...route.query, settings: 'workspace' } }" class="item quiet">
          <PhGear class="icon" />
          <span class="label">{{ t("nav.settings") }}</span>
        </RouterLink>
        <AccountMenu />
      </div>
    </footer>
  </aside>
</template>

<style scoped>
.sidebar {
  position: sticky;
  top: 0;
  display: flex;
  flex-direction: column;
  gap: var(--space-5);
  height: 100vh;
  overflow-y: auto;
  padding: var(--space-4) var(--space-3);
}
.brand {
  display: flex;
  align-items: center;
  min-height: 44px;
  padding: 0 var(--space-3);
  text-decoration: none;
}
.nav,
.tools {
  display: flex;
  flex-direction: column;
  gap: 2px;
}
/* A page: a large calm row, its icon before the name; the open one on a
   soft fill. */
.item {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  width: 100%;
  min-height: 44px;
  padding: 0 var(--space-3);
  border: 0;
  border-radius: var(--radius-lg);
  background: none;
  color: var(--fg);
  font: inherit;
  font-weight: 500;
  text-align: left;
  text-decoration: none;
  cursor: pointer;
}
.item:hover,
.item.current {
  background: var(--hover);
}
.icon {
  flex: none;
  width: 22px;
  height: 22px;
  color: var(--secondary);
}
.item.current .icon {
  color: var(--fg);
}
.label {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.count {
  color: var(--muted);
  font-size: var(--text-meta);
  font-variant-numeric: tabular-nums;
}
/* At the foot: smaller, quieter rows, the same shape. */
.item.quiet {
  min-height: 38px;
  color: var(--secondary);
  font-weight: 400;
}
.item.quiet .icon {
  width: 20px;
  height: 20px;
  color: var(--muted);
}
.item.quiet:hover,
.item.quiet:hover .icon {
  color: var(--fg);
}
.footer {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
  margin-top: auto;
}
</style>
