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
import AccountMenu from "./sidebar/AccountMenu.vue";
import Invitations from "./sidebar/Invitations.vue";
import StartGuide from "./StartGuide.vue";

// The app's frame on the left (the logo over it is the app's): the pages as
// rows of words;
// at the foot the start guide, the search (the palette), the settings and
// where one is and who one is, the workspace's and the account's menu. No
// figures here: balances and debts live on their pages.
const route = useRoute();
const dueCount = computed(() => dueNow().length);

const isCurrent = (page: (typeof PAGES)[number]) =>
  route.name === page.name || ("also" in page && page.also.some((n) => n === route.name));
</script>

<template>
  <aside class="sidebar">
    <nav class="nav">
      <RouterLink
        v-for="page in PAGES"
        :key="page.name"
        :to="{ name: page.name }"
        class="item"
        :class="{ current: isCurrent(page) }"
      >
        <span class="label">{{ t("short" in page ? page.short : page.label) }}</span>
        <span v-if="page.name === 'recurring' && dueCount" class="count">{{ dueCount }}</span>
      </RouterLink>
    </nav>

    <div class="fill"><Invitations /></div>

    <footer class="footer fill">
      <StartGuide v-if="store.loaded === session.workspaceId" />
      <button type="button" class="item tool" @click="palette.open = true">
        <PhMagnifyingGlass class="tool-icon" />
        <span class="label">{{ t("palette.find") }}</span>
        <kbd>{{ paletteKeys }}</kbd>
      </button>
      <RouterLink :to="{ query: { ...route.query, settings: 'workspace' } }" class="item tool">
        <PhGear class="tool-icon" />
        <span class="label">{{ t("nav.settings") }}</span>
      </RouterLink>
      <AccountMenu class="account-row" />
    </footer>
  </aside>
</template>

<style scoped>
/* As tall as the window, held in view as the page scrolls (the app's
   layout places it). One column the sidebar's width: the pages, the
   invitations, the foot. */
.sidebar {
  position: sticky;
  top: 0;
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  grid-template-rows: auto auto 1fr;
  gap: var(--space-5);
  overflow-y: auto;
  padding: var(--space-2) 6px var(--space-4);
}
.fill {
  width: 0;
  min-width: 100%;
}
.nav {
  display: grid;
  gap: 4px;
}
/* A page: a large calm row across the sidebar, its name alone; the open
   one on a soft fill. */
.item {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  width: 100%;
  min-height: 44px;
  padding: 0 var(--space-4);
  border: 0;
  border-radius: var(--radius-lg);
  background: none;
  color: var(--fg);
  font: inherit;
  font-size: 1rem;
  font-weight: 500;
  text-align: left;
  text-decoration: none;
  cursor: pointer;
}
.item:hover,
.item.current {
  background: var(--hover);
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
.footer {
  display: flex;
  flex-direction: column;
  gap: 4px;
  align-self: end;
}
.account-row {
  margin-top: var(--space-2);
}
/* The search and the settings: rows like the pages', quieter, an icon
   before the word; the keys that open the search on its right. */
.tool {
  color: var(--secondary);
  font-weight: 400;
}
.tool-icon {
  flex: none;
  width: 20px;
  height: 20px;
}
.tool kbd {
  border: 0;
  background: none;
  color: var(--muted);
  font: inherit;
  font-size: var(--text-sm);
}
</style>
