<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, ref, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import { getTransaction } from "@/workspace/transactions";
import { loadMoreTransactions, loadTransactions } from "@/workspace/transactionList";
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
import { useFilters } from "@/transactions/filters";
import { useEntryQuery } from "@/transactions/prefill";
import TransactionTable from "@/transactions/TransactionTable.vue";
import DueLine from "@/recurring/DueLine.vue";
import { session } from "@/app/session";
import UiAddButton from "@/ui/UiAddButton.vue";
import { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import UiEmpty from "@/ui/UiEmpty.vue";
import UiColumn from "@/ui/UiColumn.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import { isOpenOwn } from "@/accounts/own";

const { period, setAllTime } = usePeriod();
const { active: filtered, params, sort } = useFilters();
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

// The operations are a feed, newest first, a month after another as the
// page scrolls, each month under its heading. A period is a filter: chosen
// (from "+ Фильтр", a link to a day, a report's month), only it is shown.
const explicit = computed(
  () => typeof route.query.from === "string" && typeof route.query.to === "string",
);
const listRange = computed(() => (explicit.value && period.value ? period.value : {}));

watch(
  [listRange, params, sort, () => session.workspaceId],
  () =>
    loadTransactions({ ...listRange.value, ...params.value, sort: sort.value }).catch(failedToLoad),
  { immediate: true },
);

// The next month comes as the end of the list comes into view.
const end = ref<HTMLElement>();
const more = ref(false);
const observer = new IntersectionObserver(
  async ([seen]) => {
    if (!seen?.isIntersecting || !store.nextCursor || more.value) return;
    more.value = true;
    await loadMoreTransactions().catch(failedToLoad);
    more.value = false;
  },
  { rootMargin: "600px" },
);
watch(end, (el, before) => {
  if (before) observer.unobserve(before);
  if (el) observer.observe(el);
});
onBeforeUnmount(() => observer.disconnect());

const hasAccount = computed(() => store.accounts.some(isOpenOwn));

const inPeriod = (date: string) =>
  !period.value || (period.value.from <= date && date <= period.value.to);

const list = computed(() =>
  explicit.value ? store.transactions.filter((tx) => inPeriod(tx.occurred_on)) : store.transactions,
);
</script>

<template>
  <UiColumn>
    <UiPageHeader>
      {{ t("nav.transactions") }}
      <template #actions>
        <UiAddButton
          v-if="store.hasTransactions !== false && !entry?.isOpen"
          :label="t('action.record')"
          collapse
          @click="entry?.open()"
        />
      </template>
    </UiPageHeader>
    <EntryForm ref="entry" />
    <!-- What waits to be confirmed is a call to act now, not part of the list:
         no period or filter hides it. -->
    <DueLine class="page-due" />
    <FilterBar v-if="store.hasTransactions !== false" with-account period-filter />
    <FoundTotals
      v-if="filtered || explicit"
      class="found-all"
      :query="{ ...listRange, ...params }"
    />
    <TransactionTable :transactions="list" :by-amount="sort !== 'date'" :months="!explicit">
      <template #month="{ month }">
        <MonthHead :month="month" :filters="params" />
      </template>
      <template #empty>
        <NothingFound v-if="filtered" :all-time="!explicit" @all-time="setAllTime" />
        <template v-else-if="store.hasTransactions === false">
          <UiEmpty
            v-if="hasAccount"
            :title="t('empty.transactions')"
            :text="t('empty.transactions_text')"
          >
            <UiAddButton :label="t('empty.write')" @click="entry?.open()" />
          </UiEmpty>
          <UiEmpty
            v-else
            :title="t('empty.transactions')"
            :text="t('empty.transactions_no_account')"
          >
            <UiAddButton :label="t('empty.add_account')" @click="newAccountDialog.open = true" />
          </UiEmpty>
        </template>
        <EmptyMonth v-else-if="explicit" />
      </template>
    </TransactionTable>
    <div ref="end" class="end" />
  </UiColumn>
</template>

<style scoped>
/* On a working page the label is a small heading over the chips, as the
   days are over their rows; beside them it reads as a broken sentence. */
/* The reminder is set apart from the list's tools: air under it, more
   than over it, so it reads as what to do, not as part of the filters. */
.page-due {
  margin-bottom: var(--space-6);
}
/* What was found over all the months, apart from the first month's head. */
.found-all {
  margin-top: calc(-1 * var(--space-3));
}
.end {
  height: 1px;
}
</style>
