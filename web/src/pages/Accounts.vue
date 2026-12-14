<script setup lang="ts">
import { computed } from "vue";
import { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import { isMoneyAccount, shownBalance } from "@/accounts/own";
import type { Account } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import UiAddCard from "@/ui/UiAddCard.vue";
import UiCollapsible from "@/ui/UiCollapsible.vue";
import UiColumn from "@/ui/UiColumn.vue";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import UiSection from "@/ui/UiSection.vue";
import { store } from "@/workspace/store";

// One's own accounts, adding one first, as a card. Then the accounts on
// cards by what they are for: everyday money, savings, credit cards; the
// titles only when there is more than one. The archived under a toggle.
// Loans are debts: on their page.
const GROUPS = [
  { key: "everyday", types: ["card", "cash", "bank"] },
  { key: "savings", types: ["deposit", "savings"] },
  { key: "credit", types: ["credit_card"] },
] as const;

const open = computed(() => store.accounts.filter((a) => isMoneyAccount(a) && !a.archived_at));
const archived = computed(() => store.accounts.filter((a) => isMoneyAccount(a) && a.archived_at));
const groups = computed(() =>
  GROUPS.map((g) => ({
    key: g.key,
    accounts: open.value.filter((a) => (g.types as readonly string[]).includes(a.type)),
  })).filter((g) => g.accounts.length),
);

// The kind under the name, unless the name already says it.
const kindOf = (a: Account) => {
  const kind = t(`account_type.${a.type}`);
  return kind === a.name ? undefined : kind;
};
</script>

<template>
  <UiColumn>
    <UiPageHeader>{{ t("sidebar.accounts") }}</UiPageHeader>

    <UiAddCard
      :title="t('account.new_title')"
      :hint="open.length || archived.length ? undefined : t('accounts.empty')"
      @click="newAccountDialog.open = true"
    />

    <component
      :is="groups.length > 1 ? UiSection : 'div'"
      v-for="g in groups"
      :key="g.key"
      :title="t(`accounts.group.${g.key}`)"
      class="group"
    >
      <UiList>
        <UiListItem
          v-for="a in g.accounts"
          :key="a.id"
          :to="{ name: 'account', params: { id: a.id } }"
          :title="a.name"
          :meta="kindOf(a)"
        >
          <UiMoney format="full" :value="shownBalance(a)" :currency="a.currency" code />
        </UiListItem>
      </UiList>
    </component>

    <UiCollapsible
      v-if="archived.length"
      class="group"
      :label="t('sidebar.archive', { count: archived.length })"
    >
      <UiList>
        <UiListItem
          v-for="a in archived"
          :key="a.id"
          :to="{ name: 'account', params: { id: a.id } }"
          :title="a.name"
          :meta="kindOf(a)"
          quiet
        >
          <UiMoney format="full" :value="shownBalance(a)" :currency="a.currency" code />
        </UiListItem>
      </UiList>
    </UiCollapsible>
  </UiColumn>
</template>

<style scoped>
.group {
  margin-top: var(--space-5);
}
</style>
