<script setup lang="ts">
import { PhArchive, PhArrowCounterClockwise, PhTrash } from "@phosphor-icons/vue";
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from "reka-ui";
import { computed, ref, watch } from "vue";
import { RouterLink, useRoute, useRouter } from "vue-router";
import { ask } from "@/ui/confirm";
import type { Account, AccountActivity, AccountRemoval } from "@/lib/api/types";
import RemoveAccountDialog from "@/accounts/RemoveAccountDialog.vue";
import {
  accountActivity,
  accountRemoval,
  deleteAccount,
  updateAccount,
} from "@/workspace/accounts";
import { loadMoreTransactions, loadTransactions } from "@/workspace/transactionList";
import { store, transactions } from "@/workspace/store";
import { t } from "@/lib/i18n";
import { isZero, negate } from "@/lib/money";
import { usePeriod } from "@/period/period";
import { failedToLoad, failedToSave } from "@/ui/notice";
import UiAddButton from "@/ui/UiAddButton.vue";
import NotFoundPlace from "@/app/NotFoundPlace.vue";
import EmptyMonth from "@/transactions/EmptyMonth.vue";
import NothingFound from "@/transactions/NothingFound.vue";
import EntryForm from "@/transactions/EntryForm.vue";
import FilterBar from "@/transactions/FilterBar.vue";
import FoundTotals from "@/transactions/FoundTotals.vue";
import { useFilters } from "@/transactions/filters";
import TransactionTable from "@/transactions/TransactionTable.vue";
import { LIABILITY_TYPES } from "@/transactions/rows";
import DueLine from "@/recurring/DueLine.vue";
import BalanceForm from "@/accounts/BalanceForm.vue";
import UiButton from "@/ui/UiButton.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import { type MenuItem } from "@/ui/UiMenu.vue";
import UiSettingsMenu from "@/ui/UiSettingsMenu.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";

const route = useRoute();
const router = useRouter();
const { period, allTime, range, setAllTime } = usePeriod();
const { active: filtered, params, sort } = useFilters();
const entry = ref<InstanceType<typeof EntryForm>>();

const account = computed(() => store.accounts.find((a) => a.id === route.params.id));
const liability = computed(() => !!account.value && LIABILITY_TYPES.has(account.value.type));
// The API speaks in the natural sign of the account; debts are shown negative.
const shown = (amount: string) => (liability.value ? negate(amount) : amount);
const balance = computed(() => shown(account.value?.balance ?? "0"));

const activity = ref<AccountActivity | null>(null);

watch(
  [range, () => account.value?.id, params, sort],
  () => {
    if (!account.value) return;
    const account_id = account.value.id;
    loadTransactions({ ...range.value, ...params.value, account_id, sort: sort.value }).catch(
      failedToLoad,
    );
  },
  { immediate: true },
);

watch(
  [period, () => account.value?.id, () => account.value?.balance],
  async () => {
    activity.value = null;
    if (!period.value || !account.value) return;
    const { from, to } = period.value;
    activity.value = await accountActivity(account.value.id, from, to).catch((e) => {
      failedToLoad(e);
      return null;
    });
  },
  { immediate: true },
);

const summary = computed(() => {
  const a = activity.value;
  if (!a) return null;
  const [up, down] = liability.value ? [a.outflow, a.inflow] : [a.inflow, a.outflow];
  return {
    start: shown(a.opening_balance),
    income: up,
    outgo: down,
    adjusted: isZero(a.adjusted) ? null : shown(a.adjusted),
    end: shown(a.closing_balance),
  };
});

const list = computed(() =>
  transactions.value.filter(
    (tx) =>
      (!period.value ||
        (period.value.from <= tx.occurred_on && tx.occurred_on <= period.value.to)) &&
      tx.entries.some((e) => e.account_id === account.value?.id),
  ),
);

const rename = (name: string) =>
  account.value && updateAccount(account.value.id, { name }).catch(failedToSave);
// Rare and weighty, the account's own actions live in its ⋯, not by the
// balance: archiving asks first (a menu has no room for an inline "sure?"),
// bringing back does not, deleting opens the choice of what becomes of it.
async function archive() {
  const a = account.value;
  if (!a) return;
  const sure = await ask({
    title: t("account.archive_title", { name: a.name }),
    text: t("account.archive_text"),
    confirm: t("account.archive"),
  });
  if (sure) await updateAccount(a.id, { archived: true }).catch(failedToSave);
}

const unarchive = () =>
  account.value && updateAccount(account.value.id, { archived: false }).catch(failedToSave);

const accountMenu = computed<MenuItem[]>(() => [
  account.value?.archived_at
    ? { label: t("account.unarchive"), icon: PhArrowCounterClockwise, select: unarchive }
    : { label: t("account.archive"), icon: PhArchive, select: archive },
  "separator",
  { label: t("account.delete_more"), icon: PhTrash, danger: true, select: removeAccount },
]);

// An empty account (an input mistake) goes after a plain "sure?"; one with
// history opens the choice of what becomes of its operations.
const removal = ref<{ account: Account; preview: AccountRemoval } | null>(null);
const removing = ref(false);

async function removeAccount() {
  const a = account.value;
  if (!a) return;
  const preview = await accountRemoval(a.id).catch(failedToSave);
  if (!preview) return;
  if (!preview.empty) {
    removal.value = { account: a, preview };
    removing.value = true;
    return;
  }
  const sure = await ask({
    title: t("account.delete_title", { name: a.name }),
    text: t("account.delete_text"),
    confirm: t("account.delete"),
    danger: true,
  });
  if (!sure) return;
  await deleteAccount(a.id).then(leave, failedToSave);
}

const leave = () => router.push({ name: "transactions" });

// A click on the balance opens a card under it to set the real one.
const settingBalance = ref(false);
</script>

<template>
  <template v-if="account">
    <UiPageHeader>
      <UiInlineText :value="account.name" :disabled="!!account.person_id" @save="rename" />
      <template #subtitle>
        {{ t(`account_type.${account.type}`) }} · {{ account.currency }}
        <template v-if="account.person_id">
          ·
          <RouterLink
            class="person-link"
            :to="{ name: 'person', params: { id: account.person_id } }"
            >{{ t("person.all_debts") }}</RouterLink
          >
        </template>
        <template v-if="account.archived_at"> · {{ t("account.archived") }}</template>
      </template>
      <template #actions>
        <UiSettingsMenu :items="accountMenu" :label="t('account.settings')" />
      </template>
    </UiPageHeader>

    <section class="summary">
      <!-- The number itself is what one corrects: a click opens a card
           under it; the page beneath does not move. -->
      <PopoverRoot v-model:open="settingBalance">
        <PopoverTrigger
          class="balance"
          :disabled="!!account.archived_at"
          v-tip="account.archived_at || settingBalance ? undefined : t('balance.title')"
        >
          <UiMoney
            format="full"
            :value="balance"
            :currency="account.currency"
            :class="{ negative: balance.startsWith('-') }"
          />
        </PopoverTrigger>
        <PopoverPortal>
          <PopoverContent class="balance-pop" side="bottom" align="start" :side-offset="8">
            <BalanceForm :account="account" @done="settingBalance = false" />
          </PopoverContent>
        </PopoverPortal>
      </PopoverRoot>
      <!-- The month's movement and, right after it, recording: what it
           changes and the way to change it, in one line. -->
      <div class="period-row">
        <p v-if="summary && !filtered && !allTime" class="period">
          <template
            v-for="key in ['start', 'income', 'outgo', 'adjusted', 'end'] as const"
            :key="key"
          >
            <span v-if="summary[key] !== null">
              {{ t(`account.month_${key === "income" ? "in" : key === "outgo" ? "out" : key}`) }}
              <UiMoney :value="summary[key]!" :currency="account.currency" :code="false" />
            </span>
          </template>
        </p>
        <UiAddButton
          v-if="!entry?.isOpen"
          link
          :label="t('action.record')"
          @click="entry?.open()"
        />
      </div>
    </section>

    <EntryForm ref="entry" :account-id="account.id" />
    <DueLine class="page-due" :account-id="account.id" />
    <FilterBar />
    <FoundTotals v-if="filtered" :query="{ ...range, ...params, account_id: account.id }" />
    <TransactionTable
      :transactions="list"
      :account-id="account.id"
      :balance="filtered || allTime ? undefined : summary?.end"
      :by-amount="sort !== 'date'"
    >
      <template #empty>
        <NothingFound v-if="filtered || allTime" :all-time="allTime" @all-time="setAllTime" />
        <EmptyMonth v-else :account-id="account.id" />
      </template>
    </TransactionTable>
    <UiButton
      v-if="store.nextCursor"
      class="more"
      @click="loadMoreTransactions().catch(failedToLoad)"
    >
      {{ t("filter.more") }}
    </UiButton>
  </template>
  <NotFoundPlace v-else :title="t('account.not_found')" />
  <!-- Outside the account's block: deleting it must not unmount the dialog
       before it reports back. -->
  <RemoveAccountDialog
    v-if="removal"
    v-model:open="removing"
    :account="removal.account"
    :removal="removal.preview"
    @deleted="leave"
  />
</template>

<style scoped>
/* The reminder is set apart from the list's tools: air under it, more
   than over it, so it reads as what to do, not as part of the filters. */
.page-due {
  margin-bottom: var(--space-6);
}
.more {
  margin-top: var(--space-3);
}
.summary {
  margin-bottom: var(--space-5);
}
.balance {
  display: block;
  padding: 0;
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  font-size: var(--text-figure);
  letter-spacing: var(--tracking-tight);
  font-weight: 600;
  cursor: pointer;
}
.balance:disabled {
  cursor: default;
}
.balance:not(:disabled):hover {
  text-decoration: underline dotted;
  text-underline-offset: 6px;
}
.balance .negative {
  color: var(--danger);
}
.period-row {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-2) var(--space-4);
  margin-top: var(--space-1);
}
.period {
  display: flex;
  gap: var(--space-4);
  margin: 0;
  color: var(--secondary);
  font-size: var(--text-meta);
}
.muted {
  color: var(--muted);
}
.person-link {
  color: var(--accent);
  text-decoration: none;
}
</style>
