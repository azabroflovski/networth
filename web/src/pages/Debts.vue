<script setup lang="ts">
import { PhUser } from "@phosphor-icons/vue";
import { computed, ref } from "vue";
import { useRouter } from "vue-router";
import { kindIcon } from "@/accounts/kinds";
import { shownBalance } from "@/accounts/own";
import type { Account } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import { isZero } from "@/lib/money";
import NewDebtDialog from "@/people/NewDebtDialog.vue";
import UiAddButton from "@/ui/UiAddButton.vue";
import UiCollapsible from "@/ui/UiCollapsible.vue";
import UiColumn from "@/ui/UiColumn.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiNote from "@/ui/UiNote.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import { store } from "@/workspace/store";

// What is owed: one row per person, a balance per currency (plus when they
// owe me), and the loans. Those with nothing owed wait under "settled".
const router = useRouter();
const creating = ref(false);

const loanIcon = kindIcon("loan");
const active = computed(() => store.accounts.filter((a) => !a.archived_at));
const loans = computed(() => active.value.filter((a) => a.type === "loan"));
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

const owesMe = (accounts: Account[]) => !accounts[0]!.balance.startsWith("-");
</script>

<template>
  <UiColumn>
    <UiPageHeader>
      {{ t("sidebar.debts") }}
      <template #actions>
        <UiAddButton :label="t('debt.new_title')" collapse @click="creating = true" />
      </template>
    </UiPageHeader>

    <UiNote v-if="!people.length && !loans.length">
      {{ settled.length ? t("sidebar.no_debts_now") : t("sidebar.no_debts") }}
    </UiNote>
    <UiList plain v-if="people.length || loans.length">
      <UiListItem
        v-for="{ person, accounts } in people"
        :key="person.id"
        :to="{ name: 'person', params: { id: person.id } }"
        :icon="PhUser"
        :title="person.name"
        :meta="t(owesMe(accounts) ? 'person.after.owes_me' : 'person.after.i_owe')"
      >
        <UiMoney
          v-for="a in accounts"
          :key="a.id"
          format="full"
          :value="shownBalance(a)"
          :currency="a.currency"
          code
        />
      </UiListItem>
      <UiListItem
        v-for="a in loans"
        :key="a.id"
        :to="{ name: 'account', params: { id: a.id } }"
        :icon="loanIcon"
        :title="a.name"
        :meta="t('account_type.loan')"
      >
        <UiMoney format="full" :value="shownBalance(a)" :currency="a.currency" code />
      </UiListItem>
    </UiList>

    <UiCollapsible v-if="settled.length" :label="t('sidebar.settled', { count: settled.length })">
      <UiList plain>
        <UiListItem
          v-for="{ person } in settled"
          :key="person.id"
          :to="{ name: 'person', params: { id: person.id } }"
          :icon="PhUser"
          :title="person.name"
          :meta="t('person.after.settled')"
          quiet
        />
      </UiList>
    </UiCollapsible>

    <NewDebtDialog
      v-model:open="creating"
      @created="(p) => router.push({ name: 'person', params: { id: p.id } })"
    />
  </UiColumn>
</template>
