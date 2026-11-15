<script setup lang="ts">
import { computed, nextTick, ref, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import {
  getTransaction,
  loadMoreTransactions,
  loadTransactions,
  markFresh,
  store,
  transactions,
} from "@/data";
import { t } from "@/i18n";
import { usePeriod } from "@/period";
import { failedToLoad, showInfo } from "@/notice";
import EmptyMonth from "@/operations/EmptyMonth.vue";
import NothingFound from "@/operations/NothingFound.vue";
import EntryForm from "@/operations/EntryForm.vue";
import FilterBar from "@/operations/FilterBar.vue";
import FoundTotals from "@/operations/FoundTotals.vue";
import { useFilters } from "@/operations/filters";
import { KINDS } from "@/operations/form";
import { entryPrefill } from "@/operations/prefill";
import OperationTable from "@/operations/OperationTable.vue";
import DueList from "@/recurring/DueList.vue";
import { session } from "@/session";
import UiAddButton from "@/ui/UiAddButton.vue";
import { newAccountDialog } from "@/NewAccountDialog.vue";
import UiButton from "@/ui/UiButton.vue";
import UiEmpty from "@/ui/UiEmpty.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import { isOpenOwn } from "@/accounts";

const { period, allTime, range, setAllTime } = usePeriod();
const { active: filtered, params, sort } = useFilters();
const entry = ref<InstanceType<typeof EntryForm>>();

// ?entry=new (or a kind: ?entry=income), from elsewhere in the app, opens
// the entry form.
const route = useRoute();
const router = useRouter();
watch(
  () => route.query.entry,
  async (value) => {
    const kind = KINDS.find((k) => k === value);
    if (value !== "new" && !kind) return;
    const { entry: _, ...query } = route.query;
    await router.replace({ query });
    await nextTick();
    entry.value?.open(kind, entryPrefill.value ?? {});
    entryPrefill.value = null;
  },
  { immediate: true },
);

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
      showInfo(t("operation.not_found"));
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

watch(
  [range, params, sort, () => session.workspaceId],
  () => loadTransactions({ ...range.value, ...params.value, sort: sort.value }).catch(failedToLoad),
  { immediate: true },
);

const hasAccount = computed(() => store.accounts.some(isOpenOwn));

const inPeriod = (date: string) =>
  !period.value || (period.value.from <= date && date <= period.value.to);

const list = computed(() =>
  allTime.value ? transactions.value : transactions.value.filter((tx) => inPeriod(tx.occurred_on)),
);
</script>

<template>
  <UiPageHeader>
    {{ t("nav.operations") }}
    <template #actions>
      <UiAddButton
        v-if="store.hasOperations !== false"
        :label="t('action.record')"
        @click="entry?.open()"
      />
    </template>
  </UiPageHeader>
  <EntryForm ref="entry" />
  <!-- What waits to be confirmed is a call to act now, not part of the list:
         no period or filter hides it. -->
  <DueList />
  <FilterBar v-if="store.hasOperations !== false" with-account />
  <FoundTotals v-if="filtered" :query="{ ...range, ...params }" />
  <OperationTable :transactions="list" :by-amount="sort !== 'date'">
    <template #empty>
      <NothingFound v-if="filtered || allTime" :all-time="allTime" @all-time="setAllTime" />
      <template v-else-if="store.hasOperations === false">
        <UiEmpty
          v-if="hasAccount"
          :title="t('empty.operations')"
          :text="t('empty.operations_text')"
        >
          <UiAddButton :label="t('empty.write')" @click="entry?.open()" />
        </UiEmpty>
        <UiEmpty v-else :title="t('empty.operations')" :text="t('empty.operations_no_account')">
          <UiAddButton :label="t('empty.add_account')" @click="newAccountDialog.open = true" />
        </UiEmpty>
      </template>
      <EmptyMonth v-else />
    </template>
  </OperationTable>
  <UiButton
    v-if="store.nextCursor"
    class="more"
    @click="loadMoreTransactions().catch(failedToLoad)"
  >
    {{ t("filter.more") }}
  </UiButton>
</template>

<style scoped>
.more {
  margin-top: var(--space-3);
}
</style>
