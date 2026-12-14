<script setup lang="ts">
import { computed, ref } from "vue";
import { useRouter } from "vue-router";
import { shownBalance } from "@/accounts/own";
import type { Account } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import { isZero } from "@/lib/money";
import { plain, type State, stateOf } from "@/people/debt";
import NewDebtDialog from "@/people/NewDebtDialog.vue";
import UiAddCard from "@/ui/UiAddCard.vue";
import UiCollapsible from "@/ui/UiCollapsible.vue";
import UiColumn from "@/ui/UiColumn.vue";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import UiSection from "@/ui/UiSection.vue";
import { store } from "@/workspace/store";

// What is owed, adding a debt first, as a card. Then two cards: who owes
// me, and whom I owe (the loans too), the amounts without a sign: the title
// says which way. A person goes by their first currency; another one owed
// the other way keeps its sign. Those with nothing owed wait under
// "settled".
const router = useRouter();
const creating = ref(false);

const active = computed(() => store.accounts.filter((a) => !a.archived_at));
const everyone = computed(() =>
  store.people
    .map((person) => ({
      person,
      accounts: active.value.filter((a) => a.person_id === person.id && !isZero(a.balance)),
      known: active.value.some((a) => a.person_id === person.id),
    }))
    .filter((row) => row.known),
);
const owing = (state: State) =>
  everyone.value.filter((row) => row.accounts[0] && stateOf(row.accounts[0].balance) === state);
const owesMe = computed(() => owing("owes_me"));
const iOwe = computed(() => owing("i_owe"));
const loans = computed(() => active.value.filter((a) => a.type === "loan"));
const settled = computed(() => everyone.value.filter((row) => !row.accounts.length));

const amount = (a: Account, state: State) =>
  stateOf(a.balance) === state ? plain(a.balance) : a.balance;
</script>

<template>
  <UiColumn>
    <UiPageHeader>{{ t("sidebar.debts") }}</UiPageHeader>

    <UiAddCard
      :title="t('debt.new')"
      :hint="everyone.length || loans.length ? undefined : t('debts.empty')"
      @click="creating = true"
    />

    <UiSection v-if="owesMe.length" :title="t('person.owes_me')">
      <UiList>
        <UiListItem
          v-for="{ person, accounts } in owesMe"
          :key="person.id"
          :to="{ name: 'person', params: { id: person.id } }"
          :title="person.name"
        >
          <UiMoney
            v-for="a in accounts"
            :key="a.id"
            format="full"
            :value="amount(a, 'owes_me')"
            :currency="a.currency"
            code
          />
        </UiListItem>
      </UiList>
    </UiSection>

    <UiSection v-if="iOwe.length || loans.length" :title="t('person.i_owe')">
      <UiList>
        <UiListItem
          v-for="{ person, accounts } in iOwe"
          :key="person.id"
          :to="{ name: 'person', params: { id: person.id } }"
          :title="person.name"
        >
          <UiMoney
            v-for="a in accounts"
            :key="a.id"
            format="full"
            :value="amount(a, 'i_owe')"
            :currency="a.currency"
            code
          />
        </UiListItem>
        <UiListItem
          v-for="a in loans"
          :key="a.id"
          :to="{ name: 'account', params: { id: a.id } }"
          :title="a.name"
          :meta="t('account_type.loan')"
        >
          <UiMoney format="full" :value="plain(shownBalance(a))" :currency="a.currency" code />
        </UiListItem>
      </UiList>
    </UiSection>

    <UiCollapsible
      v-if="settled.length"
      class="settled"
      :label="t('sidebar.settled', { count: settled.length })"
    >
      <UiList>
        <UiListItem
          v-for="{ person } in settled"
          :key="person.id"
          :to="{ name: 'person', params: { id: person.id } }"
          :title="person.name"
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

<style scoped>
.settled {
  margin-top: var(--space-5);
}
</style>
