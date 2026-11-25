<script setup lang="ts">
import { PhPlus } from "@phosphor-icons/vue";
import { computed } from "vue";
import { useRoute, useRouter } from "vue-router";
import { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import { isOpenOwn } from "@/accounts/own";
import { formatDate, monthRange } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import PeriodSwitch from "@/period/PeriodSwitch.vue";
import { usePeriod } from "@/period/period";
import CategoriesSection from "@/report/CategoriesSection.vue";
import FlowSection from "@/report/FlowSection.vue";
import ReportScope from "@/report/ReportScope.vue";
import { useReport } from "@/report/useReport";
import { capital } from "@/report/words";
import WorthSection from "@/report/WorthSection.vue";
import EmptyMonth from "@/transactions/EmptyMonth.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCallout from "@/ui/UiCallout.vue";
import UiEmpty from "@/ui/UiEmpty.vue";
import UiLink from "@/ui/UiLink.vue";
import UiLoading from "@/ui/UiLoading.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import { store } from "@/workspace/store";

// The period at a glance: figures in their places, short ("57,2 млн", the
// exact one on hover), and under each block at most one sentence on what
// they mean, with at most one figure in it and none repeated from beside it.
// Before the two parts, what needs doing for the report to be whole.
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
  <UiPageHeader>
    {{ t("nav.report") }}
    <template v-if="store.hasTransactions !== false" #subtitle><ReportScope :r="r" /></template>
    <template #actions>
      <PeriodSwitch v-if="store.hasTransactions !== false" allow-all-time />
    </template>
  </UiPageHeader>
  <!-- Nothing yet: what the report will be, and the first step towards it,
       an account before anything can be written. -->
  <UiEmpty
    v-if="store.hasTransactions === false"
    :title="t('empty.report')"
    :text="t(hasAccount ? 'empty.report_text' : 'empty.report_no_account')"
  >
    <UiButton
      v-if="hasAccount"
      variant="primary"
      @click="router.push({ name: 'transactions', query: { entry: 'new' } })"
    >
      <PhPlus /> {{ t("empty.write") }}
    </UiButton>
    <UiButton v-else variant="primary" @click="newAccountDialog.open = true">
      <PhPlus /> {{ t("empty.add_account") }}
    </UiButton>
  </UiEmpty>
  <!-- Before history began: say so, and where it begins. -->
  <p v-else-if="beforeStart" class="before">
    {{ t("report.before_start", { day: formatDate(startedOn!, locale) }) }}
    <UiLink arrow @click="setPeriod(monthRange(startedOn!.slice(0, 7)))">{{
      t("report.to_start")
    }}</UiLink>
  </p>
  <EmptyMonth
    v-else-if="!started || nothing"
    :title="
      capital(t(started ? 'report.empty_period' : 'report.empty_future', { period: periodTitle }))
    "
  />
  <UiLoading v-else-if="!report" />
  <div v-else class="report">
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
    <FlowSection :r="r" />
    <WorthSection :r="r" />
    <CategoriesSection :r="r" />
  </div>
</template>

<style scoped>
/* Rows across the page's width, each a section under its title: what the
   period did, what there is, where the money went, where it came from. */
.report {
  display: flex;
  flex-direction: column;
}
.report > :first-child {
  margin-top: 0;
}
.before {
  margin: 0;
  color: var(--muted);
}
</style>
