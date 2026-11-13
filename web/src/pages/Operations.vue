<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { loadMoreTransactions, loadTransactions, store, transactions } from "@/data";
import { t } from "@/i18n";
import { usePeriod } from "@/period";
import { showError } from "@/notice";
import EmptyMonth from "@/operations/EmptyMonth.vue";
import NothingFound from "@/operations/NothingFound.vue";
import Welcome from "@/operations/Welcome.vue";
import EntryForm from "@/operations/EntryForm.vue";
import FilterBar from "@/operations/FilterBar.vue";
import { useFilters } from "@/operations/filters";
import OperationTable from "@/operations/OperationTable.vue";
import DueList from "@/recurring/DueList.vue";
import { session } from "@/session";
import UiAddButton from "@/ui/UiAddButton.vue";
import UiButton from "@/ui/UiButton.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";

const { period, allTime, range, setAllTime } = usePeriod();
const { active: filtered, params, sort } = useFilters();
const entry = ref<InstanceType<typeof EntryForm>>();
const fail = (e: unknown) => showError(e, (code) => t("error.load", { code }));

watch(
  [range, params, sort, () => session.workspaceId],
  () => loadTransactions({ ...range.value, ...params.value, sort: sort.value }).catch(fail),
  { immediate: true },
);

// A workspace without an account of its own starts with the welcome step.
const welcoming = ref(!store.accounts.some((a) => a.type !== "person"));

const inPeriod = (date: string) =>
  !period.value || (period.value.from <= date && date <= period.value.to);

const list = computed(() =>
  allTime.value ? transactions.value : transactions.value.filter((tx) => inPeriod(tx.occurred_on)),
);
</script>

<template>
  <UiPageHeader>
    {{ t("nav.operations") }}
    <template v-if="!welcoming" #actions>
      <UiAddButton @click="entry?.open()" />
    </template>
  </UiPageHeader>
  <Welcome v-if="welcoming" @done="welcoming = false" />
  <template v-else>
    <EntryForm ref="entry" />
    <!-- What waits to be confirmed is a call to act now, not part of the list:
         no period or filter hides it. -->
    <DueList />
    <FilterBar with-account />
    <OperationTable
      :transactions="list"
      :partial="!!store.nextCursor"
      :all-time="allTime"
      :by-amount="sort !== 'date'"
    >
      <template #empty>
        <NothingFound v-if="filtered || allTime" :all-time="allTime" @all-time="setAllTime" />
        <EmptyMonth v-else />
      </template>
    </OperationTable>
    <UiButton v-if="store.nextCursor" class="more" @click="loadMoreTransactions().catch(fail)">
      {{ t("filter.more") }}
    </UiButton>
  </template>
</template>

<style scoped>
.more {
  margin-top: var(--space-3);
}
</style>
