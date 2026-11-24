<script setup lang="ts">
import { computed } from "vue";
import { RouterLink, useRouter } from "vue-router";
import NewAccountDialog, { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import { palette, paletteKeys } from "@/command/palette";
import { t } from "@/lib/i18n";
import { dueNow } from "@/recurring/due";
import UiBadge from "@/ui/UiBadge.vue";
import { store } from "@/workspace/store";
import { PAGES } from "./pages";
import { session } from "./session";
import AccountsGroup from "./sidebar/AccountsGroup.vue";
import DebtsGroup from "./sidebar/DebtsGroup.vue";
import Invitations from "./sidebar/Invitations.vue";
import { useSidebarRoute } from "./sidebar/rows";
import UserMenu from "./sidebar/UserMenu.vue";
import WorkspaceMenu from "./sidebar/WorkspaceMenu.vue";
import StartGuide from "./StartGuide.vue";

// The workspace, the way to find anything and the pages, the accounts and
// what is owed; at the foot, the first steps and the person signed in.
const router = useRouter();
const { isCurrent } = useSidebarRoute();
// Payments waiting to be marked: due today or earlier.
const dueCount = computed(() => dueNow().length);
</script>

<template>
  <aside class="sidebar">
    <WorkspaceMenu />
    <Invitations />

    <nav class="nav">
      <button type="button" class="find" @click="palette.open = true">
        {{ t("palette.find") }}
        <kbd>{{ paletteKeys }}</kbd>
      </button>
      <RouterLink
        v-for="page in PAGES"
        :key="page.name"
        :to="{ name: page.name }"
        :class="{ current: isCurrent(page.name) }"
      >
        {{ t(page.label) }}
        <UiBadge v-if="page.name === 'recurring' && dueCount" class="due">{{ dueCount }}</UiBadge>
      </RouterLink>
    </nav>

    <AccountsGroup />
    <DebtsGroup />

    <NewAccountDialog
      v-model:open="newAccountDialog.open"
      @created="(a) => router.push({ name: 'account', params: { id: a.id } })"
    />

    <footer class="footer">
      <StartGuide v-if="store.loaded === session.workspaceId" />
      <UserMenu />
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
  padding: var(--space-3);
  border-right: 1px solid var(--rule);
}
.nav {
  display: flex;
  flex-direction: column;
  gap: 2px;
  margin-top: calc(-1 * var(--space-3));
}
.nav a,
.nav .find {
  display: flex;
  justify-content: space-between;
  gap: var(--space-3);
  width: 100%;
  padding: 6px var(--space-2);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--fg);
  font: inherit;
  text-align: left;
  text-decoration: none;
}
.nav a:hover,
.nav .find:hover {
  background: var(--hover);
}
.nav a,
.nav .find {
  justify-content: flex-start;
  align-items: center;
  gap: var(--space-2);
  color: var(--muted);
}
.due,
.find kbd {
  margin-left: auto;
}
.nav a.current {
  background: var(--hover);
  color: var(--fg);
  font-weight: 500;
}
.footer {
  margin-top: auto;
}
</style>
