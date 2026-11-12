<script setup lang="ts">
import { computed } from "vue";
import { RouterLink, useRoute } from "vue-router";
import type { Account } from "@/api/types";
import { locale, t } from "@/i18n";
import { negate } from "@/money";
import { LIABILITY_TYPES } from "@/operations/rows";
import { exponentOf, netWorth, store, workspace } from "@/sample";
import UiMoney from "@/ui/UiMoney.vue";

const route = useRoute();
const debtTypes = new Set(["receivable", "payable", "loan"]);

const active = computed(() => store.accounts.filter((a) => !a.archived_at));
const groups = computed(
  () =>
    [
      { key: "sidebar.accounts", accounts: active.value.filter((a) => !debtTypes.has(a.type)) },
      { key: "sidebar.debts", accounts: active.value.filter((a) => debtTypes.has(a.type)) },
    ] as const,
);

const mainCurrency = computed(() => {
  const counts = new Map<string, number>();
  for (const a of active.value) counts.set(a.currency, (counts.get(a.currency) ?? 0) + 1);
  return [...counts].toSorted((a, b) => b[1] - a[1])[0]?.[0];
});

const shown = (a: Account) => (LIABILITY_TYPES.has(a.type) ? negate(a.balance) : a.balance);
const nav = [
  { to: "/", key: "nav.operations", name: "operations" },
  { to: "/report", key: "nav.report", name: "report" },
  { to: "/settings", key: "nav.settings", name: "settings" },
] as const;
</script>

<template>
  <aside class="sidebar">
    <div class="workspace">{{ workspace.name }}</div>

    <nav class="nav">
      <RouterLink
        v-for="item in nav"
        :key="item.to"
        :to="item.to"
        :class="{ current: route.name === item.name }"
      >
        {{ t(item.key) }}
      </RouterLink>
    </nav>

    <section>
      <h2>{{ t("sidebar.net_worth") }}</h2>
      <p v-for="n in netWorth" :key="n.currency" class="worth">
        <UiMoney :value="n.net" :currency="n.currency" :exponent="exponentOf(n.currency)" />
      </p>
    </section>

    <section v-for="group in groups" v-show="group.accounts.length" :key="group.key">
      <h2>{{ t(group.key) }}</h2>
      <RouterLink
        v-for="a in group.accounts"
        :key="a.id"
        :to="{
          name: 'account',
          params: { id: a.id },
          query: route.query.month ? { month: route.query.month } : {},
        }"
        class="account"
        :class="{ current: route.name === 'account' && route.params.id === a.id }"
      >
        <span class="name">{{ a.name }}</span>
        <UiMoney
          :value="shown(a)"
          :currency="a.currency"
          :exponent="exponentOf(a.currency)"
          :hide-code="a.currency === mainCurrency"
          :class="{ negative: shown(a).startsWith('-') }"
        />
      </RouterLink>
    </section>

    <footer class="footer">
      <button type="button" class="locale" @click="locale = locale === 'ru' ? 'en' : 'ru'">
        {{ t("locale.switch") }}
      </button>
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
  border-right: 1px solid var(--rule);
}
.workspace {
  padding: 0 var(--space-2);
  font-weight: 600;
}
.nav {
  display: flex;
  flex-direction: column;
  margin-top: calc(-1 * var(--space-2));
}
.nav a,
.account {
  display: flex;
  justify-content: space-between;
  gap: var(--space-3);
  padding: 6px var(--space-2);
  border-radius: var(--radius);
  color: var(--fg);
  text-decoration: none;
}
.nav a:hover,
.account:hover {
  background: var(--hover);
}
.nav a {
  color: var(--muted);
}
.nav a.current {
  color: var(--fg);
  font-weight: 500;
}
.account.current {
  font-weight: 600;
}
h2 {
  margin: 0 0 var(--space-1);
  padding: 0 var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 500;
}
.worth {
  margin: 0;
  padding: 0 var(--space-2);
  font-size: var(--text-lg);
  font-weight: 600;
}
.name {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.negative {
  color: var(--danger);
}
.footer {
  margin-top: auto;
}
.locale {
  padding: var(--space-1) var(--space-2);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  cursor: pointer;
}
.locale:hover {
  color: var(--fg);
  background: var(--hover);
}
</style>
