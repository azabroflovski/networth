<script setup lang="ts">
import { computed, ref } from "vue";
import { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import { t } from "@/lib/i18n";
import UiMoney from "@/ui/UiMoney.vue";
import { store } from "@/workspace/store";
import { shownBalance, useSidebarRoute } from "./rows";
import SidebarGroup from "./SidebarGroup.vue";
import SidebarRow from "./SidebarRow.vue";

// One's own accounts with their balances (short, the exact one on hover;
// the currency always after it: accounts differ in it). The archived wait
// under a toggle. Loans are debts: in the next group.
const { accountLink, isCurrent } = useSidebarRoute();
const showArchive = ref(false);
const own = computed(() =>
  store.accounts.filter((a) => !a.archived_at && a.type !== "person" && a.type !== "loan"),
);
const archived = computed(() => store.accounts.filter((a) => a.archived_at));
</script>

<template>
  <SidebarGroup
    :title="t('sidebar.accounts')"
    :add-label="t('account.new_title')"
    @add="newAccountDialog.open = true"
  >
    <SidebarRow
      v-for="a in own"
      :key="a.id"
      :to="accountLink(a)"
      :current="isCurrent('account', a.id)"
    >
      {{ a.name }}
      <template #amount><UiMoney :value="shownBalance(a)" :currency="a.currency" /></template>
    </SidebarRow>
    <p v-if="own.length === 0" class="none">{{ t("sidebar.no_accounts") }}</p>
    <SidebarRow
      v-if="archived.length"
      muted
      class="toggle"
      :aria-expanded="showArchive"
      @click="showArchive = !showArchive"
    >
      {{ t("sidebar.archive", { count: archived.length }) }}
    </SidebarRow>
    <template v-if="showArchive">
      <SidebarRow
        v-for="a in archived"
        :key="a.id"
        :to="accountLink(a)"
        :current="isCurrent('account', a.id)"
        muted
      >
        {{ a.name }}
        <template #amount><UiMoney :value="shownBalance(a)" :currency="a.currency" /></template>
      </SidebarRow>
    </template>
  </SidebarGroup>
</template>

<style scoped>
.none {
  margin: 0;
  padding: 6px var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
}
.toggle {
  font-size: var(--text-sm);
}
</style>
