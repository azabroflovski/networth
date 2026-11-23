<script setup lang="ts">
import {
  PhCaretUpDown,
  PhGear,
  PhPaintBrush,
  PhPlus,
  PhSignOut,
  PhTranslate,
  PhUserCircle,
} from "@phosphor-icons/vue";
import { computed, ref, watch } from "vue";
import { RouterLink, useRoute, useRouter } from "vue-router";
import type { Account, Invitation } from "@/lib/api/types";
import { mainCurrency } from "@/rates/choice";
import { store } from "@/workspace/store";
import { PAGES } from "./pages";
import { dueNow } from "@/recurring/due";
import { palette, paletteKeys } from "@/command/palette";
import { localDate } from "@/lib/dates";
import { LANGUAGES, locale, t } from "@/lib/i18n";
import { THEMES, theme } from "./theme";
import { isZero, negate } from "@/lib/money";
import NewAccountDialog, { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import NewDebtDialog from "@/people/NewDebtDialog.vue";
import { failedToSave } from "@/ui/notice";
import { LIABILITY_TYPES } from "@/transactions/rows";
import { logout, selectWorkspace, session, setLanguage, workspace } from "./session";
import UiButton from "@/ui/UiButton.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import UiLink from "@/ui/UiLink.vue";
import UiMoney from "@/ui/UiMoney.vue";
import StartGuide from "./StartGuide.vue";
import { acceptInvitation, myInvitations } from "@/workspace/workspaces";
import UiBadge from "@/ui/UiBadge.vue";

const route = useRoute();
const router = useRouter();

// Settings open as a window over the current page.
const openSettings = (section: string) =>
  router.push({ query: { ...route.query, settings: section } });
const creatingDebt = ref(false);
const showArchive = ref(false);
const invitations = ref<Invitation[]>([]);

// Everything about the workspace lives in its menu: switching and its
// settings (the activity log among them).
const workspaceMenu = computed<MenuItem[]>(() => [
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
  { label: t("nav.settings"), icon: PhGear, select: () => openSettings("workspace") },
]);

const userMenu = computed<MenuItem[]>(() => [
  { heading: session.user?.email ?? "" },
  { label: t("profile.title"), icon: PhUserCircle, select: () => openSettings("profile") },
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

watch(
  () => session.user?.id,
  async () => {
    invitations.value = await myInvitations().catch(() => []);
  },
  { immediate: true },
);

async function accept(id: string) {
  try {
    await acceptInvitation(id);
    invitations.value = invitations.value.filter((i) => i.id !== id);
    router.push({ name: "home" });
  } catch (e) {
    failedToSave(e);
  }
}

async function signOut() {
  await logout();
  router.push({ name: "login" });
}

const debtTypes = new Set(["person", "loan"]);
const active = computed(() => store.accounts.filter((a) => !a.archived_at));
const archived = computed(() => store.accounts.filter((a) => a.archived_at));
const ownAccounts = computed(() => active.value.filter((a) => !debtTypes.has(a.type)));
const loans = computed(() => active.value.filter((a) => a.type === "loan"));
const debtAccounts = computed(() => active.value.filter((a) => debtTypes.has(a.type)));

// One row per person, with a balance per currency: plus when they owe me.
// Those with nothing owed wait under "settled", as archived accounts do.
const everyone = computed(() =>
  store.people
    .map((person) => ({
      person,
      accounts: active.value.filter((a) => a.person_id === person.id && !isZero(a.balance)),
      known: active.value.some((a) => a.person_id === person.id),
    }))
    .filter((row) => row.known),
);
const people = computed(() => everyone.value.filter((row) => row.accounts.length));
const settled = computed(() => everyone.value.filter((row) => !row.accounts.length));
const showSettled = ref(false);

const shown = (a: Account) => (LIABILITY_TYPES.has(a.type) ? negate(a.balance) : a.balance);
const accountLink = (a: Account) => ({
  name: "account",
  params: { id: a.id },
  query: route.query.month ? { month: route.query.month } : {},
});
// Payments waiting to be marked: due today or earlier.
const dueCount = computed(() => dueNow().length);

const isCurrent = (name: string, id?: string) =>
  route.name === name && (id === undefined || route.params.id === id);
</script>

<template>
  <aside class="sidebar">
    <!-- The workspace: a quiet word above its name says what this is. -->
    <UiMenu :items="workspaceMenu">
      <template #trigger>
        <button type="button" class="switcher">
          <span class="workspace-what">
            <span class="workspace-label">{{ t("workspace.label") }}</span>
            <span class="workspace-name">{{ workspace?.name }}</span>
          </span>
          <PhCaretUpDown class="workspace-caret" />
        </button>
      </template>
    </UiMenu>

    <div v-for="inv in invitations" :key="inv.id" class="invitation">
      <span>{{ t("workspace.invited", { name: inv.workspace_name ?? "" }) }}</span>
      <UiButton class="accept" @click="accept(inv.id)">{{ t("workspace.accept") }}</UiButton>
    </div>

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

    <section>
      <div class="group-head">
        <h2 class="group-title">{{ t("sidebar.accounts") }}</h2>
        <button
          type="button"
          class="group-add"
          v-tip="t('account.new_title')"
          @click="newAccountDialog.open = true"
        >
          <PhPlus />
        </button>
      </div>
      <RouterLink
        v-for="a in ownAccounts"
        :key="a.id"
        :to="accountLink(a)"
        class="account"
        :class="{ current: isCurrent('account', a.id) }"
      >
        <span class="label">{{ a.name }}</span>
        <!-- Short, the exact balance on hover; the currency always after it:
             accounts differ in it. -->
        <UiMoney :value="shown(a)" :currency="a.currency" />
      </RouterLink>
      <p v-if="ownAccounts.length === 0" class="no-accounts">{{ t("sidebar.no_accounts") }}</p>
      <button
        v-if="archived.length"
        type="button"
        class="account muted archive-toggle"
        :aria-expanded="showArchive"
        @click="showArchive = !showArchive"
      >
        {{ t("sidebar.archive", { count: archived.length }) }}
      </button>
      <template v-if="showArchive">
        <RouterLink
          v-for="a in archived"
          :key="a.id"
          :to="accountLink(a)"
          class="account muted"
          :class="{ current: isCurrent('account', a.id) }"
        >
          <span class="label">{{ a.name }}</span>
          <UiMoney :value="shown(a)" :currency="a.currency" />
        </RouterLink>
      </template>
    </section>

    <section>
      <div class="group-head">
        <h2 class="group-title">{{ t("sidebar.debts") }}</h2>
        <button
          type="button"
          class="group-add"
          v-tip="t('debt.new_title')"
          @click="creatingDebt = true"
        >
          <PhPlus />
        </button>
      </div>
      <!-- Nothing owed: said once, with the way to those settled. -->
      <p v-if="!people.length && !loans.length" class="no-accounts">
        <template v-if="settled.length">
          {{ t("sidebar.no_debts_now") }} ·
          <UiLink :aria-expanded="showSettled" @click="showSettled = !showSettled">{{
            t("sidebar.settled_link", { count: settled.length })
          }}</UiLink>
        </template>
        <template v-else>{{ t("sidebar.no_debts") }}</template>
      </p>
      <RouterLink
        v-for="{ person, accounts } in people"
        :key="person.id"
        :to="{ name: 'person', params: { id: person.id } }"
        class="account debt"
        :class="{ current: isCurrent('person', person.id) }"
      >
        <span class="label">{{ person.name }}</span>
        <span class="amounts">
          <UiMoney
            v-for="a in accounts"
            :key="a.id"
            :value="shown(a)"
            :currency="a.currency"
            :code="!(a.currency === mainCurrency)"
          />
        </span>
      </RouterLink>
      <RouterLink
        v-for="a in loans"
        :key="a.id"
        :to="accountLink(a)"
        class="account debt"
        :class="{ current: isCurrent('account', a.id) }"
      >
        <span class="label">{{ a.name }}</span>
        <UiMoney :value="shown(a)" :currency="a.currency" :code="!(a.currency === mainCurrency)" />
      </RouterLink>
      <button
        v-if="settled.length && (people.length || loans.length)"
        type="button"
        class="account muted archive-toggle"
        :aria-expanded="showSettled"
        @click="showSettled = !showSettled"
      >
        {{ t("sidebar.settled", { count: settled.length }) }}
      </button>
      <template v-if="showSettled">
        <RouterLink
          v-for="{ person } in settled"
          :key="person.id"
          :to="{ name: 'person', params: { id: person.id } }"
          class="account muted"
          :class="{ current: isCurrent('person', person.id) }"
        >
          <span class="label">{{ person.name }}</span>
        </RouterLink>
      </template>
    </section>

    <NewAccountDialog
      v-model:open="newAccountDialog.open"
      @created="(a) => router.push({ name: 'account', params: { id: a.id } })"
    />
    <NewDebtDialog
      v-model:open="creatingDebt"
      @created="(p) => router.push({ name: 'person', params: { id: p.id } })"
    />

    <footer class="footer">
      <StartGuide v-if="store.loaded === session.workspaceId" />
      <UiMenu :items="userMenu" side="top">
        <template #trigger>
          <button type="button" class="switcher user">
            <PhUserCircle class="user-icon" />
            <span class="user-name">{{ session.user?.name }}</span>
            <PhCaretUpDown class="workspace-caret" />
          </button>
        </template>
      </UiMenu>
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
/* The workspace's and the user's menus open from a full-width row. */
.switcher {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  width: 100%;
  padding: 6px var(--space-2);
  border-radius: var(--radius);
  text-align: left;
}
.switcher:hover,
.switcher[data-state="open"] {
  background: var(--hover);
}
.workspace-what {
  display: flex;
  flex: 1;
  flex-direction: column;
  min-width: 0;
}
.workspace-label {
  color: var(--muted);
  font-size: var(--text-xs);
  line-height: 1.3;
}
.workspace-name {
  overflow: hidden;
  font-size: var(--text);
  font-weight: 600;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.workspace-caret {
  flex: none;
  color: var(--muted);
}
.invitation {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
  padding: var(--space-2);
  border: 1px solid var(--rule);
  border-radius: var(--radius);
  font-size: var(--text-sm);
}
.accept {
  align-self: flex-start;
}
.nav {
  display: flex;
  flex-direction: column;
  margin-top: calc(-1 * var(--space-3));
}
.nav a,
.nav .find,
.account {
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
.nav .find:hover,
.account:hover {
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
.account.current {
  background: var(--hover);
}
.account.muted {
  color: var(--muted);
  cursor: pointer;
}
.no-accounts {
  margin: 0;
  padding: 6px var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
}
.archive-toggle {
  font-size: var(--text-sm);
}
.group-head {
  display: flex;
  align-items: center;
  margin-bottom: 2px;
}
/* A section's label, as labels over columns: small capitals set apart. */
.group-title {
  flex: 1;
  margin: 0;
  padding: 2px var(--space-2);
  color: var(--muted);
  font-size: var(--text-xs);
  font-weight: 500;
  letter-spacing: var(--tracking-caps);
  text-transform: uppercase;
}
.group-add {
  display: inline-grid;
  place-items: center;
  width: 22px;
  height: 22px;
  padding: 0;
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  cursor: pointer;
}
.group-add:hover {
  color: var(--fg);
  background: var(--hover);
}
.amounts {
  display: flex;
  flex-direction: column;
  align-items: flex-end;
}
.label {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
/* A balance never wraps or shrinks: the name gives way. */
.account > .money {
  flex-shrink: 0;
  white-space: nowrap;
}
.footer {
  margin-top: auto;
}
.user {
  color: var(--muted);
}
.user:hover {
  color: var(--fg);
}
.user-icon {
  flex: none;
}
.user-name {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
</style>
