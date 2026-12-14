<script setup lang="ts">
import { computed, nextTick, ref, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import { getTransaction } from "@/workspace/transactions";
import { loadTransactions } from "@/workspace/transactionList";
import { markFresh, store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import { usePeriod } from "@/period/period";
import { failedToLoad, showInfo } from "@/app/notice";
import EmptyMonth from "@/transactions/EmptyMonth.vue";
import NothingFound from "@/transactions/NothingFound.vue";
import EntryForm from "@/transactions/EntryForm.vue";
import FilterBar from "@/transactions/FilterBar.vue";
import FoundTotals from "@/transactions/FoundTotals.vue";
import MonthHead from "@/transactions/MonthHead.vue";
import MonthIndex from "@/transactions/MonthIndex.vue";
import { useFeed } from "@/transactions/feed";
import { useFilters } from "@/transactions/filters";
import { useEntryQuery } from "@/transactions/prefill";
import TransactionTable from "@/transactions/TransactionTable.vue";
import { session } from "@/app/session";
import UiAddCard from "@/ui/UiAddCard.vue";
import { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import UiColumn from "@/ui/UiColumn.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import { isOpenOwn, shownBalance } from "@/accounts/own";

const { setAllTime } = usePeriod();
const { active: filtered, filters, params, sort } = useFilters();
const entry = ref<InstanceType<typeof EntryForm>>();

useEntryQuery(entry);

const route = useRoute();
const router = useRouter();

// Resolves once `ok` holds.
function until(ok: () => boolean) {
  return new Promise<void>((resolve) => {
    if (ok()) return resolve();
    const stop = watch(ok, (now) => {
      if (!now) return;
      stop();
      resolve();
    });
  });
}

// ?op=<id>, a link to one operation: its day, the row brought into view
// and marked. The link is gone from the address once followed.
watch(
  () => route.query.op,
  async (id) => {
    if (typeof id !== "string") return;
    const tx = await getTransaction(id).catch(() => null);
    if (!tx) {
      showInfo(t("transaction.not_found"));
      await router.replace({ query: {} });
      return;
    }
    await router.replace({ query: { from: tx.occurred_on, to: tx.occurred_on } });
    await until(() => !store.loading && store.transactions.some((x) => x.id === id));
    markFresh([id], 4000);
    await nextTick();
    document.querySelector(`[data-id="${id}"]`)?.scrollIntoView({ block: "center" });
  },
  { immediate: true },
);

// The operations are a feed, newest first, each month under its heading;
// a period chosen shows only it (useFeed).
const { explicit, range: listRange, within } = useFeed();

watch(
  [listRange, params, sort, () => session.workspaceId],
  () =>
    loadTransactions({ ...listRange.value, ...params.value, sort: sort.value }).catch(failedToLoad),
  { immediate: true },
);

const hasAccount = computed(() => store.accounts.some(isOpenOwn));

const list = computed(() => store.transactions.filter((tx) => within(tx.occurred_on)));
// Narrowed to one account, the feed is that account's, as its page once
// was: rows read from its side (signed transfers, "на «Вклад»"); with only
// that filter, each row's balance after it on hover, and writing one down
// starts on it.
const accountId = computed(() => filters.value.account);
const onlyAccount = computed(
  () => !!accountId.value && Object.entries(filters.value).every(([k, v]) => k === "account" || !v),
);
const accountBalance = computed(() => {
  const a = store.accounts.find((x) => x.id === accountId.value);
  return a && onlyAccount.value && !explicit.value ? shownBalance(a) : undefined;
});

const monthly = computed(() => !!list.value.length && !explicit.value && sort.value === "date");
</script>

<template>
  <UiColumn class="page">
    <FilterBar v-if="store.hasTransactions !== false" with-account period-filter>
      <UiPageHeader class="title">{{ t("nav.transactions") }}</UiPageHeader>
    </FilterBar>
    <UiPageHeader v-else>{{ t("nav.transactions") }}</UiPageHeader>
    <FoundTotals
      v-if="filtered || explicit"
      class="found-all"
      :query="{ ...listRange, ...params }"
    />
    <!-- With no months in the list (none yet, a period, by amount), the form
         opens here. -->
    <EntryForm v-if="!monthly" ref="entry" :account-id="accountId" />
    <div class="feed">
      <TransactionTable
        :transactions="list"
        :account-id="accountId"
        :balance="accountBalance"
        :by-amount="sort !== 'date'"
        :months="!explicit"
      >
        <template #month="{ month, first }">
          <MonthHead :month="month" :filters="params" />
          <!-- Writing one down, in the first month as a card of its own, where
               it will appear; not while searching or narrowing, where it may
               not show. The form opens in its place. -->
          <template v-if="first && monthly">
            <EntryForm ref="entry" :account-id="accountId" />
            <UiAddCard
              v-if="!entry?.isOpen && (!filtered || onlyAccount) && !explicit"
              class="add"
              :title="t('action.record_one')"
              @click="entry?.open()"
            />
          </template>
        </template>
        <template #empty>
          <NothingFound v-if="filtered" :all-time="!explicit" @all-time="setAllTime" />
          <template v-else-if="store.hasTransactions === false">
            <UiAddCard
              v-if="hasAccount"
              :title="t('action.record_one')"
              :hint="t('empty.transactions_text')"
              @click="entry?.open()"
            />
            <UiAddCard
              v-else
              :title="t('account.new_title')"
              :hint="t('empty.transactions_no_account')"
              @click="newAccountDialog.open = true"
            />
          </template>
          <EmptyMonth v-else-if="explicit" />
        </template>
      </TransactionTable>
      <!-- Beside the feed on a wide screen, from its first month down. -->
      <div v-if="!explicit && store.hasTransactions" class="aside"><MonthIndex /></div>
    </div>
    <div ref="feed-end" class="end" />
  </UiColumn>
</template>

<style scoped>
/* What was found over all the months, apart from the first month's head. */
.found-all {
  margin-top: calc(-1 * var(--space-3));
}
.feed {
  position: relative;
}
/* In the tools' line: its own air is the line's. */
.title {
  margin: 0;
}
.add {
  margin-top: var(--space-3);
}
/* In the free space right of the column, from the feed's first month down. */
.aside {
  position: absolute;
  top: 0;
  bottom: 0;
  left: calc(100% + var(--space-6));
  width: 150px;
}
@media (max-width: 1279px) {
  .aside {
    display: none;
  }
}
.end {
  height: 1px;
}
</style>
