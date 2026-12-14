<script setup lang="ts">
import { computed } from "vue";
import { useRoute } from "vue-router";
import { useLimitEditor } from "@/category/limit";
import { formatMonthSince } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import UiSection from "@/ui/UiSection.vue";
import CategoryList from "./CategoryList.vue";
import type { Row } from "./summary";
import type { ReportState } from "./useReport";

// Where the money went and where it came from: the categories of each side,
// spending with its limits (set in place on a whole month).
const props = defineProps<{ r: ReportState }>();
const { compare, estimated, expenses, incomes, load, month, range, shownIn } = props.r;

// Limits set in place, on a whole month: from that month on.
const limitEditor = useLimitEditor({
  currency: () => shownIn.value,
  month: () => month.value!,
  reload: load,
});
const since = computed(() => (month.value ? formatMonthSince(month.value, locale.value) : ""));
// A category opens in the currency the report shows (?in kept).
const route = useRoute();
const link = (row: Row) =>
  row.id
    ? { name: "category", params: { id: row.id }, query: { in: route.query.in } }
    : { name: "transactions", query: { category: "none", ...range.value } };
</script>

<template>
  <UiSection v-if="expenses.length" :title="t('report.where_went')">
    <CategoryList
      :rows="expenses"
      :currency="shownIn"
      :whole="estimated"
      :link="link"
      :compared="!!compare"
      side="expense"
      :editor="month ? limitEditor : undefined"
      :since="since"
    />
  </UiSection>
  <!-- One income category is said in the first sentence. -->
  <UiSection v-if="incomes.length > 1" :title="t('report.where_from')">
    <CategoryList
      :rows="incomes"
      :currency="shownIn"
      :whole="estimated"
      :link="link"
      :compared="!!compare"
      side="income"
    />
  </UiSection>
</template>
