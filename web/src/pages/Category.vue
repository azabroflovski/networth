<script setup lang="ts">
import { PhArrowRight } from "@phosphor-icons/vue";
import { computed, nextTick, ref, watch } from "vue";
import { RouterLink, useRoute } from "vue-router";
import type { CategoryMonths, IncomeExpenseReport } from "@/api/types";
import { ask } from "@/confirm";
import CurrencyMenu from "@/CurrencyMenu.vue";
import { mostAccountsFirst, useCurrencyChoice } from "@/currencyChoice";
import { categoryMonths, exponentOf, incomeExpense, setBudget, store } from "@/data";
import { formatMonthSince, localDate, monthRange } from "@/dates";
import { locale, t } from "@/i18n";
import { toMinor } from "@/money";
import { showError } from "@/notice";
import NotFoundPlace from "@/NotFoundPlace.vue";
import MonthBars from "@/category/MonthBars.vue";
import { keptWithin, monthlyAverage, type Month } from "@/category/story";
import { aheadOfMonth, monthElapsed } from "@/report/story";
import { session } from "@/session";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiMoney from "@/ui/UiMoney.vue";
import { type MenuItem } from "@/ui/UiMenu.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import UiSettingsMenu from "@/ui/UiSettingsMenu.vue";

// A category on its own, told in one paragraph: this month against its limit,
// how it usually goes and how often it stayed within the limit; then the
// months as bars with the limit drawn, this month's subcategories, the way to
// its operations. The limit is set, changed or ended from the gear (or the
// quiet link when there is none), in place of the words. One currency's
// accounts at a time, as on the report.
const route = useRoute();
const id = computed(() => String(route.params.id));
const category = computed(() => store.categories.find((c) => c.id === id.value));
const parent = computed(() => store.categories.find((c) => c.id === category.value?.parent_id));
const spending = computed(() => category.value?.kind === "expense");

const month = localDate().slice(0, 7);
const thisMonth = monthRange(month);
const report = ref<CategoryMonths | null>(null);
const flow = ref<IncomeExpenseReport | null>(null);

const fail = (e: unknown) => showError(e, (code) => t("error.load", { code }));
async function load() {
  if (!category.value) return;
  try {
    [report.value, flow.value] = await Promise.all([
      categoryMonths(id.value),
      incomeExpense(thisMonth.from, localDate()),
    ]);
  } catch (e) {
    fail(e);
  }
}
watch([id, () => session.workspaceId, category], load, { immediate: true });

// Nothing through it yet: the currency most accounts are in, to set a limit.
const currencies = computed(() => {
  const seen = new Set(report.value?.months.flatMap((m) => m.currencies.map((c) => c.currency)));
  const any = seen.size > 0;
  if (!any) for (const a of store.accounts) if (!a.person_id) seen.add(a.currency);
  const all = mostAccountsFirst([...seen], (c) => c);
  return any ? all : all.slice(0, 1);
});
const chosen = useCurrencyChoice(currencies);
const exponent = computed(() => exponentOf(chosen.value));

const months = computed<Month[]>(() =>
  (report.value?.months ?? []).map((m) => {
    const c = m.currencies.find((x) => x.currency === chosen.value);
    return { month: m.month, total: c?.total ?? "0", limit: c?.limit ?? null };
  }),
);
const now = computed(() => months.value.at(-1));
// The bars from the first month with anything in it (or a limit).
const shownMonths = computed(() => {
  const first = months.value.findIndex((m) => /[1-9]/.test(m.total) || m.limit);
  return first < 0 ? [] : months.value.slice(first);
});
const nothingYet = computed(() => !shownMonths.value.some((m) => /[1-9]/.test(m.total)));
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
  const c = flow.value?.currencies.find((x) => x.currency === chosen.value);
  const rows = spending.value ? c?.expense.categories : c?.income.categories;
  return rows?.find((r) => r.category_id === id.value)?.subcategories ?? [];
});

const operations = computed(() => ({
  name: "operations",
  query: { category: id.value, from: thisMonth.from, to: thisMonth.to },
}));

// The gear: the limit set, changed or ended, from this month on.
const settings = computed<MenuItem[]>(() => [
  {
    label: now.value?.limit ? t("report.change_limit") : t("category.set_limit"),
    select: startEditing,
  },
  ...(now.value?.limit ? [{ label: t("category.end"), select: endLimit }] : []),
]);

// The limit: set or changed from this month on; ended with 0.
const editing = ref(false);
const amount = ref<string | null>(null);
async function startEditing() {
  amount.value = now.value?.limit ?? null;
  editing.value = true;
  await nextTick();
  document.querySelector<HTMLInputElement>(".limit-field input")?.select();
}
async function saveLimit() {
  editing.value = false;
  if (!amount.value || !/[1-9]/.test(amount.value)) return;
  await writeLimit(amount.value);
}
async function endLimit() {
  const sure = await ask({
    title: t("category.end_title"),
    text: t("category.end_text"),
    confirm: t("category.end"),
  });
  if (sure) await writeLimit("0");
}
async function writeLimit(value: string) {
  try {
    await setBudget(id.value, chosen.value, value, month);
    await load();
  } catch (e) {
    showError(e, (code) => t("error.save", { code }));
  }
}
function onKey(event: KeyboardEvent) {
  if (event.key === "Enter") {
    event.preventDefault();
    saveLimit();
  } else if (event.key === "Escape") {
    editing.value = false;
  }
}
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
        <CurrencyMenu v-model="chosen" :currencies="currencies" />
        <UiSettingsMenu v-if="spending" :items="settings" :label="t('category.settings')" />
      </template>
    </UiPageHeader>

    <section v-if="report && now" class="story">
      <!-- The limit set in place of the words, said as they say it. -->
      <p v-if="editing" class="told limit-field">
        {{ t("category.limit") }}
        <UiAmountField v-model="amount" :currency="chosen" :exponent="exponent" @keydown="onKey" />
        {{ t("report.limit_from", { month: formatMonthSince(month, locale) }) }}
        <UiButton variant="primary" @click="saveLimit">{{ t("edit.save") }}</UiButton>
        <UiButton variant="quiet" @click="editing = false">{{ t("edit.cancel") }}</UiButton>
      </p>
      <p v-else-if="nothingYet" class="told">
        {{ t("category.nothing_yet") }}
        <button
          v-if="spending && !now.limit"
          type="button"
          class="quiet-link"
          @click="startEditing"
        >
          {{ t("category.set_limit_link") }}
        </button>
      </p>
      <!-- This month against its limit, then how it usually goes. -->
      <p v-else class="told">
        {{ t("category.this_month") }}
        <UiMoney :value="now.total" :currency="chosen" :exponent="exponent" /><template
          v-if="now.limit"
        >
          {{ " " + t("category.of_limit") }}
          <UiMoney :value="now.limit" :currency="chosen" :exponent="exponent" hide-code /></template
        ><template v-if="over"> — <span class="warn">{{ t("category.over") }}</span></template
        ><template v-else-if="ahead">
          — <span class="warn">{{ t("category.ahead") }}</span></template
        >.
        <template v-if="average">
          {{ spending ? t("category.usually_goes") : t("category.usually_comes") }}
          <UiMoney :value="average.amount" :currency="chosen" :exponent="exponent" />
          {{ t("category.a_month")
          }}<template v-if="kept"
            >, {{ t("category.kept_months", { kept: kept.kept, of: kept.of }) }}</template
          >.
        </template>
        <button
          v-if="spending && !now.limit"
          type="button"
          class="quiet-link"
          @click="startEditing"
        >
          {{ t("category.set_limit_link") }}
        </button>
      </p>

      <MonthBars
        v-if="shownMonths.length > 1"
        class="chart"
        :months="shownMonths"
        :currency="chosen"
        :exponent="exponent"
      />

      <p v-if="subcategories.length" class="subs">
        {{ t("category.subs_this_month") }}
        <template v-for="(s, i) in subcategories" :key="s.category_id">
          <RouterLink :to="{ name: 'category', params: { id: s.category_id } }">{{
            s.name
          }}</RouterLink>
          <UiMoney :value="s.total" :currency="chosen" :exponent="exponent" hide-code /><template
            v-if="i < subcategories.length - 1"
          >
            ·
          </template>
        </template>
      </p>
      <RouterLink :to="operations" class="to-operations">
        {{ t("category.operations") }} <PhArrowRight :size="12" />
      </RouterLink>
    </section>
  </template>
  <NotFoundPlace v-else :title="t('category.not_found')" />
</template>

<style scoped>
.story {
  display: flex;
  flex-direction: column;
  gap: var(--space-4);
}
.told {
  max-width: 640px;
  margin: 0;
  font-size: var(--text-lg);
  line-height: 1.6;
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
.quiet-link {
  padding: 0;
  margin-left: var(--space-1);
  border: 0;
  background: none;
  color: var(--accent);
  font: inherit;
  font-size: var(--text-sm);
  cursor: pointer;
}
.quiet-link:hover {
  text-decoration: underline;
}
.limit-field :deep(input) {
  width: 160px;
}
.chart {
  margin-top: var(--space-2);
}
.subs {
  margin: 0;
  color: var(--muted);
}
.subs a {
  margin-right: var(--space-1);
  color: var(--fg);
  text-decoration: none;
}
.subs a:hover {
  text-decoration: underline;
}
.to-operations {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  align-self: flex-start;
  color: var(--accent);
  font-size: var(--text-sm);
  text-decoration: none;
}
.to-operations:hover {
  text-decoration: underline;
}
</style>
