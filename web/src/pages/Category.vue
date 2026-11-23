<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { RouterLink, useRoute } from "vue-router";
import type { CategoryMonths, IncomeExpenseReport } from "@/lib/api/types";
import CurrencyMenu from "@/rates/CurrencyMenu.vue";
import Estimate from "@/rates/Estimate.vue";
import { mostAccountsFirst, useMoneyView } from "@/rates/choice";
import { categoryMonths, incomeExpense } from "@/workspace/reports";
import { exponentOf } from "@/lib/money";
import { store } from "@/workspace/store";
import { formatMonthSince, localDate, monthRange } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { isZero, toMinor } from "@/lib/money";
import { failedToLoad } from "@/ui/notice";
import NotFoundPlace from "@/app/NotFoundPlace.vue";
import { useLimitEditor } from "@/category/limit";
import MonthBars from "@/category/MonthBars.vue";
import {
  aheadOfMonth,
  keptWithin,
  monthElapsed,
  monthlyAverage,
  type Month,
} from "@/category/story";
import { session } from "@/app/session";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiLead from "@/ui/UiLead.vue";
import UiLink from "@/ui/UiLink.vue";
import UiNote from "@/ui/UiNote.vue";
import UiMoney from "@/ui/UiMoney.vue";
import { type MenuItem } from "@/ui/UiMenu.vue";
import UiLoading from "@/ui/UiLoading.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import UiSettingsMenu from "@/ui/UiSettingsMenu.vue";

// A category on its own, told in one paragraph: this month against its limit,
// how it usually goes and how often it stayed within the limit; then the
// months as bars with the limit drawn, this month's subcategories, the way to
// its operations. The limit is set, changed or ended from the gear (or the
// quiet link when there is none), in place of the words. As on the report,
// all of it in the base currency by the rates, or one currency's accounts
// at a time.
const route = useRoute();
const id = computed(() => String(route.params.id));
const category = computed(() => store.categories.find((c) => c.id === id.value));
const parent = computed(() => store.categories.find((c) => c.id === category.value?.parent_id));
const spending = computed(() => category.value?.kind === "expense");

const month = localDate().slice(0, 7);
const thisMonth = monthRange(month);
// By currency (which ones there are), and as shown: the same, or all of it
// in the base currency.
const apart = ref<CategoryMonths | null>(null);
const report = ref<CategoryMonths | null>(null);
const flow = ref<IncomeExpenseReport | null>(null);

// Nothing through it yet: the currency most accounts are in, to set a limit.
const currencies = computed(() => {
  const seen = new Set(apart.value?.months.flatMap((m) => m.currencies.map((c) => c.currency)));
  const any = seen.size > 0;
  if (!any) for (const a of store.accounts) if (!a.person_id) seen.add(a.currency);
  const all = mostAccountsFirst([...seen], (c) => c);
  return any ? all : all.slice(0, 1);
});
const { chosen, allIn, shownIn, all } = useMoneyView(currencies);
const exponent = computed(() => exponentOf(shownIn.value));

async function load() {
  if (!category.value) return;
  const into = allIn.value;
  try {
    const [byCurrency, inOne, f] = await Promise.all([
      categoryMonths(id.value),
      into ? categoryMonths(id.value, 6, into) : null,
      incomeExpense(thisMonth.from, localDate(), undefined, into),
    ]);
    apart.value = byCurrency;
    report.value = inOne ?? byCurrency;
    flow.value = f;
  } catch (e) {
    failedToLoad(e);
  }
}
watch([id, () => session.workspaceId, category, allIn], load, { immediate: true });

const months = computed<Month[]>(() =>
  (report.value?.months ?? []).map((m) => {
    const c = m.currencies.find((x) => x.currency === shownIn.value);
    return { month: m.month, total: c?.total ?? "0", limit: c?.limit ?? null };
  }),
);
const now = computed(() => months.value.at(-1));
// The bars from the first month with anything in it (or a limit).
const shownMonths = computed(() => {
  const first = months.value.findIndex((m) => !isZero(m.total) || m.limit);
  return first < 0 ? [] : months.value.slice(first);
});
const nothingYet = computed(() => !shownMonths.value.some((m) => !isZero(m.total)));
const average = computed(() => monthlyAverage(months.value, exponent.value));
const kept = computed(() => keptWithin(months.value, exponent.value));

const elapsed = monthElapsed(localDate());
const share = computed(() => {
  const limit = now.value?.limit;
  if (!limit || !now.value) return null;
  return Number((toMinor(now.value.total, exponent.value) * 100n) / toMinor(limit, exponent.value));
});
const over = computed(() => (share.value ?? 0) > 100);
const ahead = computed(() => share.value !== null && aheadOfMonth(share.value, elapsed));

const subcategories = computed(() => {
  const c = flow.value?.currencies.find((x) => x.currency === shownIn.value);
  const rows = spending.value ? c?.expense.categories : c?.income.categories;
  return rows?.find((r) => r.category_id === id.value)?.subcategories ?? [];
});

const transactionsLink = computed(() => ({
  name: "transactions",
  query: { category: id.value, from: thisMonth.from, to: thisMonth.to },
}));

// The gear: the limit set, changed or ended, from this month on.
const settings = computed<MenuItem[]>(() => [
  {
    label: now.value?.limit ? t("category.change_limit") : t("category.set_limit"),
    select: startEditing,
  },
  ...(now.value?.limit ? [{ label: t("category.end"), select: endLimit }] : []),
]);

// The limit: set or changed from this month on; ended with 0.
const limit = useLimitEditor({ currency: () => shownIn.value, month: () => month, reload: load });
const startEditing = () =>
  limit.start({ id: id.value, name: category.value?.name ?? "", limit: now.value?.limit });
const endLimit = () => limit.end(id.value);
const { editing, amount, save: saveLimit, onKey } = limit;
</script>

<template>
  <template v-if="category">
    <UiPageHeader>
      {{ category.name }}
      <template #subtitle>
        {{
          parent
            ? t("category.sub_of", { name: parent.name })
            : spending
              ? t("category.of_spending")
              : t("category.of_income")
        }}
      </template>
      <template #actions>
        <CurrencyMenu v-model="chosen" :currencies="currencies" :all="all" />
        <UiSettingsMenu v-if="spending" :items="settings" :label="t('category.settings')" />
      </template>
    </UiPageHeader>

    <UiLoading v-if="!report" />
    <section v-else-if="report && now" class="story">
      <!-- The limit set in place of the words, said as they say it. -->
      <UiLead v-if="editing" class="limit-field">
        {{ t("category.limit") }}
        <UiAmountField
          v-model="amount"
          style="width: 160px"
          :currency="shownIn"
          :exponent="exponent"
          @keydown="onKey"
        />
        {{ t("category.limit_from", { month: formatMonthSince(month, locale) }) }}
        <UiButton variant="primary" @click="saveLimit">{{ t("edit.save") }}</UiButton>
        <UiButton variant="quiet" @click="editing = null">{{ t("edit.cancel") }}</UiButton>
      </UiLead>
      <UiLead v-else-if="nothingYet">
        {{ t("category.nothing_yet") }}
        <UiLink v-if="spending && !now.limit" class="set-limit" @click="startEditing">{{
          t("category.set_limit_link")
        }}</UiLink>
      </UiLead>
      <!-- This month against its limit, then how it usually goes. -->
      <UiLead v-else>
        {{ t("category.this_month") }}
        <Estimate
          v-if="allIn && report?.conversion"
          :total="{ ...report.conversion, amount: now.total }"
          :note="t('category.all_in_note')"
        />
        <UiMoney v-else :value="now.total" :currency="shownIn" /><template v-if="now.limit">
          {{ " " + t("category.of_limit") }}
          <button
            v-if="spending"
            v-tip="t('category.change_limit')"
            type="button"
            class="editable"
            @click="startEditing"
          >
            <UiMoney :value="now.limit" :currency="shownIn" />
          </button>
          <UiMoney v-else :value="now.limit" :currency="shownIn" /></template
        ><template v-if="over"> — <span class="warn">{{ t("category.over") }}</span></template
        ><template v-else-if="ahead">
          — <span class="warn">{{ t("category.ahead") }}</span></template
        >.
        <template v-if="average">
          {{ spending ? t("category.usually_goes") : t("category.usually_comes") }}
          <UiMoney :value="average.amount" :currency="shownIn" />
          {{ t("category.a_month")
          }}<template v-if="kept"
            >, {{ t("category.kept_months", { kept: kept.kept, of: kept.of }) }}</template
          >.
        </template>
        <UiLink v-if="spending && !now.limit" class="set-limit" @click="startEditing">{{
          t("category.set_limit_link")
        }}</UiLink>
      </UiLead>

      <MonthBars
        v-if="shownMonths.length > 1"
        class="chart"
        :months="shownMonths"
        :currency="shownIn"
        :exponent="exponent"
      />

      <UiNote v-if="subcategories.length" class="subs">
        {{ t("category.subs_this_month") }}
        <template v-for="(s, i) in subcategories" :key="s.category_id">
          <RouterLink :to="{ name: 'category', params: { id: s.category_id } }">{{
            s.name
          }}</RouterLink>
          <UiMoney :value="s.total" :currency="shownIn" /><template
            v-if="i < subcategories.length - 1"
          >
            ·
          </template>
        </template>
      </UiNote>
      <UiLink :to="transactionsLink" arrow class="to-transactions">{{
        t("category.transactions")
      }}</UiLink>
    </section>
  </template>
  <NotFoundPlace v-else :title="t('category.not_found')" />
</template>

<style scoped>
/* A value changed in place: a soft frame on hover. */
.editable {
  padding: 1px var(--space-1);
  border: 1px solid transparent;
  border-radius: var(--radius);
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.editable:hover {
  border-color: var(--rule-strong);
}
.story {
  display: flex;
  flex-direction: column;
  gap: var(--space-4);
}
.warn {
  color: var(--danger);
}
.limit-field {
  max-width: none;
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-2);
}
.chart {
  margin-top: var(--space-2);
}
.subs a {
  margin-right: var(--space-1);
  color: var(--fg);
  text-decoration: none;
}
.subs a:hover {
  text-decoration: underline;
}
.to-transactions {
  align-self: flex-start;
  font-size: var(--text-sm);
}
.set-limit {
  margin-left: var(--space-1);
  font-size: var(--text-sm);
}
</style>
