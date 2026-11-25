<script setup lang="ts">
import { computed } from "vue";
import { useRoute } from "vue-router";
import { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import { kindIcon } from "@/accounts/kinds";
import { isMoneyAccount, shownBalance } from "@/accounts/own";
import type { Account } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import UiAddButton from "@/ui/UiAddButton.vue";
import UiCollapsible from "@/ui/UiCollapsible.vue";
import UiColumn from "@/ui/UiColumn.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiNote from "@/ui/UiNote.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import { store } from "@/workspace/store";

// One's own accounts with their balances, the kind under the name; the
// archived under a toggle. Loans are debts: on their page.
const route = useRoute();

const open = computed(() => store.accounts.filter((a) => isMoneyAccount(a) && !a.archived_at));
const archived = computed(() => store.accounts.filter((a) => isMoneyAccount(a) && a.archived_at));

const link = (a: Account) => ({
  name: "account",
  params: { id: a.id },
  query: route.query.month ? { month: route.query.month } : {},
});
// The kind under the name, unless the name already says it.
const kindOf = (a: Account) => {
  const kind = t(`account_type.${a.type}`);
  return kind === a.name ? undefined : kind;
};
</script>

<template>
  <UiColumn>
    <UiPageHeader>
      {{ t("sidebar.accounts") }}
      <template #actions>
        <UiAddButton
          :label="t('account.new_title')"
          collapse
          @click="newAccountDialog.open = true"
        />
      </template>
    </UiPageHeader>

    <UiNote v-if="!open.length">{{ t("sidebar.no_accounts") }}</UiNote>
    <UiList plain v-if="open.length">
      <UiListItem
        v-for="a in open"
        :key="a.id"
        :to="link(a)"
        :icon="kindIcon(a.type)"
        :title="a.name"
        :meta="kindOf(a)"
      >
        <UiMoney format="full" :value="shownBalance(a)" :currency="a.currency" code />
      </UiListItem>
    </UiList>

    <UiCollapsible v-if="archived.length" :label="t('sidebar.archive', { count: archived.length })">
      <UiList plain>
        <UiListItem
          v-for="a in archived"
          :key="a.id"
          :to="link(a)"
          :icon="kindIcon(a.type)"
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
