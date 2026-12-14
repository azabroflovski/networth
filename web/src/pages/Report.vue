<script setup lang="ts">
import { computed } from "vue";
import { useRoute, useRouter } from "vue-router";
import { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import { isOpenOwn } from "@/accounts/own";
import { formatDate, monthRange } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { usePeriod } from "@/period/period";
import CategoriesSection from "@/report/CategoriesSection.vue";
import FlowRow from "@/report/FlowRow.vue";
import ReportScope from "@/report/ReportScope.vue";
import { useReport } from "@/report/useReport";
import { capital } from "@/report/words";
import WorthHead from "@/report/WorthHead.vue";
import EmptyMonth from "@/transactions/EmptyMonth.vue";
import UiAddCard from "@/ui/UiAddCard.vue";
import UiCallout from "@/ui/UiCallout.vue";
import UiLink from "@/ui/UiLink.vue";
import UiLoading from "@/ui/UiLoading.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import { store } from "@/workspace/store";

// From the outcome to its detail: under the title the chips of what it
// counts (period, accounts, currency); then the net worth at the period's
// end, how it moved and its months; what came, went and is left, three
// figures; what needs doing for the report to be whole; where the money
// went (and came from, if from more than one place). A column, as the
// home page.
const router = useRouter();
const route = useRoute();
const { set: setPeriod } = usePeriod();
const r = useReport();
const {
  expenses,
  incomes,
  missing,
  periodTitle,
  range,
  report,
  started,
  startedOn,
  unsorted,
  worth,
} = r;

const hasAccount = computed(() => store.accounts.some(isOpenOwn));
// The whole period before the first operation: nothing to tell but that.
const beforeStart = computed(
  () => !!report.value && !!startedOn.value && range.value.to < startedOn.value,
);
const nothing = computed(
  () => report.value && !worth.value && expenses.value.length === 0 && incomes.value.length === 0,
);
</script>

<template>
  <div class="page">
    <UiPageHeader class="title">{{ t("nav.report") }}</UiPageHeader>
    <!-- Nothing yet: what the report will be, and the first step towards it,
         an account before anything can be written. -->
    <template v-if="store.hasTransactions === false">
      <UiAddCard
        v-if="hasAccount"
        :title="t('action.record_one')"
        :hint="t('empty.report_text')"
        @click="router.push({ name: 'transactions', query: { entry: 'new' } })"
      />
      <UiAddCard
        v-else
        :title="t('account.new_title')"
        :hint="t('empty.report_no_account')"
        @click="newAccountDialog.open = true"
      />
    </template>
    <template v-else>
      <ReportScope :r="r" class="scope" />
      <!-- Before history began: say so, and where it begins. -->
      <p v-if="beforeStart" class="before">
        {{ t("report.before_start", { day: formatDate(startedOn!, locale) }) }}
        <UiLink arrow @click="setPeriod(monthRange(startedOn!.slice(0, 7)))">{{
          t("report.to_start")
        }}</UiLink>
      </p>
      <EmptyMonth
        v-else-if="!started || nothing"
        :title="
          capital(
            t(started ? 'report.empty_period' : 'report.empty_future', { period: periodTitle }),
          )
        "
      />
      <UiLoading v-else-if="!report" />
      <div v-else class="report">
        <WorthHead :r="r" />
        <FlowRow :r="r" class="flow" />
        <!-- What needs doing for the report to be whole: one thing at a time. -->
        <UiCallout
          v-if="missing.length"
          :action="t('callout.add_rate')"
          :to="{ query: { ...route.query, settings: 'rates' } }"
        >
          {{ t("callout.no_rate", { codes: missing.join(", ") }) }}
        </UiCallout>
        <UiCallout
          v-else-if="unsorted"
          :action="t('report.sort_out')"
          :to="{ name: 'transactions', query: { category: 'none', ...range } }"
        >
          {{ t("callout.unsorted", { n: unsorted }) }}
        </UiCallout>
        <CategoriesSection :r="r" />
      </div>
    </template>
  </div>
</template>

<style scoped>
/* A column as wide as the home page's: the sentence reads, the chart fits. */
.page {
  max-width: 640px;
  margin-inline: auto;
  container-type: inline-size;
}
.page .title {
  margin-bottom: var(--space-3);
}
.scope {
  margin-bottom: var(--space-5);
}
.report {
  display: flex;
  flex-direction: column;
  gap: var(--space-4);
}
.report :deep(.ui-section) {
  margin-top: var(--space-3);
}
.report > :first-child {
  margin-top: 0;
}
.flow {
  margin-top: var(--space-4);
}
.before {
  margin: 0;
  color: var(--muted);
}
</style>
