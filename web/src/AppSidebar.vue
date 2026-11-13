<script setup lang="ts">
import {
  PhCaretUpDown,
  PhClockCounterClockwise,
  PhGear,
  PhPaintBrush,
  PhPlus,
  PhSignOut,
  PhTranslate,
  PhUserCircle,
} from "@phosphor-icons/vue";
import { computed, ref, watch } from "vue";
import { RouterLink, useRoute, useRouter } from "vue-router";
import type { Account, Invitation } from "@/api/types";
import { exponentOf, store } from "@/data";
import { localDate } from "@/dates";
import { LANGUAGES, locale, t } from "@/i18n";
import { THEMES, theme } from "@/theme";
import { negate } from "@/money";
import NewAccountDialog, { newAccountDialog } from "@/NewAccountDialog.vue";
import NewDebtDialog from "@/people/NewDebtDialog.vue";
import { showError } from "@/notice";
import { LIABILITY_TYPES } from "@/operations/rows";
import { logout, selectWorkspace, session, workspace } from "@/session";
import UiButton from "@/ui/UiButton.vue";
import UiDialog from "@/ui/UiDialog.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiTextField from "@/ui/UiTextField.vue";
import { acceptInvitation, createWorkspace, myInvitations } from "@/workspaces";
import UiBadge from "@/ui/UiBadge.vue";

const route = useRoute();
const router = useRouter();

// Settings open as a window over the current page.
const openSettings = (section: string) =>
  router.push({ query: { ...route.query, settings: section } });
const creatingDebt = ref(false);
const creatingWorkspace = ref(false);
const workspaceName = ref("");
const showArchive = ref(false);
const invitations = ref<Invitation[]>([]);

// Everything about the workspace lives in its menu: switching, its
// settings and its activity log.
const workspaceMenu = computed<MenuItem[]>(() => [
  { heading: t("workspace.list") },
  ...session.workspaces.map((w) => ({
    label: w.name,
    checked: w.id === session.workspaceId,
    select: () => {
      if (w.id === session.workspaceId) return;
      selectWorkspace(w.id);
      router.push({ name: "operations" });
    },
  })),
  {
    label: t("workspace.new"),
    icon: PhPlus,
    select: () => {
      workspaceName.value = "";
      creatingWorkspace.value = true;
    },
  },
  "separator",
  { label: t("nav.settings"), icon: PhGear, select: () => openSettings("workspace") },
  {
    label: t("nav.activity"),
    icon: PhClockCounterClockwise,
    select: () => router.push({ name: "activity" }),
  },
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
      select: () => (locale.value = l.value),
    })),
  },
  "separator",
  { label: t("auth.logout"), icon: PhSignOut, select: signOut },
]);

async function addWorkspace() {
  const name = workspaceName.value.trim();
  if (!name) return;
  try {
    await createWorkspace(name);
    creatingWorkspace.value = false;
    router.push({ name: "operations" });
  } catch (e) {
    showError(e, (code) => t("error.save", { code }));
  }
}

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
    router.push({ name: "operations" });
  } catch (e) {
    showError(e, (code) => t("error.save", { code }));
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
const people = computed(() =>
  store.people
    .map((person) => ({
      person,
      accounts: active.value.filter((a) => a.person_id === person.id),
    }))
    .filter((row) => row.accounts.length),
);

const mainCurrency = computed(() => {
  const counts = new Map<string, number>();
  for (const a of active.value) counts.set(a.currency, (counts.get(a.currency) ?? 0) + 1);
  return [...counts].toSorted((a, b) => b[1] - a[1])[0]?.[0];
});

const shown = (a: Account) => (LIABILITY_TYPES.has(a.type) ? negate(a.balance) : a.balance);
const accountLink = (a: Account) => ({
  name: "account",
  params: { id: a.id },
  query: route.query.month ? { month: route.query.month } : {},
});
// Payments waiting to be marked: due today or earlier.
const dueNow = computed(() => store.due.filter((d) => d.due_on <= localDate()).length);

const isCurrent = (name: string, id?: string) =>
  route.name === name && (id === undefined || route.params.id === id);
</script>

<template>
  <aside class="sidebar">
    <UiMenu :items="workspaceMenu" class="workspace">
      <span class="workspace-name">{{ workspace?.name }}</span>
      <PhCaretUpDown class="workspace-caret" />
    </UiMenu>

    <div v-for="inv in invitations" :key="inv.id" class="invitation">
      <span>{{ t("workspace.invited", { name: inv.workspace_name ?? "" }) }}</span>
      <UiButton @click="accept(inv.id)">{{ t("workspace.accept") }}</UiButton>
    </div>

    <nav class="nav">
      <RouterLink :to="{ name: 'operations' }" :class="{ current: isCurrent('operations') }">
        {{ t("nav.all_operations") }}
      </RouterLink>
      <RouterLink :to="{ name: 'report' }" :class="{ current: isCurrent('report') }">
        {{ t("nav.report") }}
      </RouterLink>
      <RouterLink :to="{ name: 'recurring' }" :class="{ current: isCurrent('recurring') }">
        {{ t("nav.recurring") }}
        <UiBadge v-if="dueNow" class="due">{{ dueNow }}</UiBadge>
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
        <UiMoney
          :value="shown(a)"
          :currency="a.currency"
          :exponent="exponentOf(a.currency)"
          :hide-code="a.currency === mainCurrency"
        />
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
          <UiMoney
            :value="shown(a)"
            :currency="a.currency"
            :exponent="exponentOf(a.currency)"
            hide-code
          />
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
      <p v-if="!people.length && !loans.length" class="no-accounts">
        {{ t("sidebar.no_debts") }}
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
            :exponent="exponentOf(a.currency)"
            :hide-code="a.currency === mainCurrency"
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
        <UiMoney
          :value="shown(a)"
          :currency="a.currency"
          :exponent="exponentOf(a.currency)"
          :hide-code="a.currency === mainCurrency"
        />
      </RouterLink>
    </section>

    <NewAccountDialog
      v-model:open="newAccountDialog.open"
      @created="(a) => router.push({ name: 'account', params: { id: a.id } })"
    />
    <NewDebtDialog
      v-model:open="creatingDebt"
      @created="(p) => router.push({ name: 'person', params: { id: p.id } })"
    />
    <UiDialog v-model:open="creatingWorkspace" :title="t('workspace.new')">
      <form class="new-workspace" @submit.prevent="addWorkspace">
        <p class="hint">{{ t("workspace.new_hint") }}</p>
        <UiTextField v-model="workspaceName" :placeholder="t('workspace.name_placeholder')" />
        <div class="dialog-actions">
          <UiButton @click="creatingWorkspace = false">{{ t("edit.cancel") }}</UiButton>
          <UiButton type="submit" variant="primary">{{ t("account.create") }}</UiButton>
        </div>
      </form>
    </UiDialog>

    <footer class="footer">
      <UiMenu :items="userMenu" side="top" class="user">
        <PhUserCircle class="user-icon" />
        <span class="user-name">{{ session.user?.name }}</span>
        <PhCaretUpDown class="workspace-caret" />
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
/* The menu triggers are rendered by UiMenu, out of this component's scope. */
.sidebar :deep(.workspace),
.sidebar :deep(.user) {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  width: 100%;
  padding: 6px var(--space-2);
  border-radius: var(--radius);
  text-align: left;
}
.sidebar :deep(.workspace:hover),
.sidebar :deep(.user:hover),
.sidebar :deep(.workspace[data-state="open"]),
.sidebar :deep(.user[data-state="open"]) {
  background: var(--hover);
}
.workspace-name {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  font-size: 15px;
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
.invitation :deep(.btn) {
  align-self: flex-start;
}
.nav {
  display: flex;
  flex-direction: column;
  margin-top: calc(-1 * var(--space-3));
}
.nav a,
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
.account:hover {
  background: var(--hover);
}
.nav a {
  color: var(--muted);
}
.due {
  margin-left: auto;
}
.nav a.current {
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
.group-title {
  flex: 1;
  margin: 0;
  padding: 2px var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 500;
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
/* Accounts take two lines: the whole width for the name, the balance under
   it. Debts keep one: names of people are short, and a person's balances in
   several currencies stack on the right. */
.account:not(.debt):has(.label + *) {
  flex-direction: column;
  gap: 0;
}
.account:not(.debt):has(.label + *) > :not(.label) {
  color: var(--muted);
  font-size: var(--text-sm);
}
.new-workspace {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
}
.hint {
  margin: 0;
  color: var(--muted);
}
.dialog-actions {
  display: flex;
  justify-content: flex-end;
  gap: var(--space-2);
}
.footer {
  margin-top: auto;
}
.sidebar :deep(.user) {
  color: var(--muted);
}
.sidebar :deep(.user:hover) {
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
