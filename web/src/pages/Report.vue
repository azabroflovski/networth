<script setup lang="ts">
import { PhArrowRight, PhPlus } from "@phosphor-icons/vue";
import { computed, nextTick, ref, watch } from "vue";
import { RouterLink, useRouter } from "vue-router";
import type { BudgetReport, IncomeExpenseReport } from "@/api/types";
import PeriodSwitch from "@/PeriodSwitch.vue";
import CurrencyMenu from "@/CurrencyMenu.vue";
import { useCurrencyChoice } from "@/currencyChoice";
import { budgetReport, exponentOf, incomeExpense, setBudget, store } from "@/data";
import { formatDay, localDate, monthRange } from "@/dates";
import { locale, t } from "@/i18n";
import { negate } from "@/money";
import { usePeriod, wholeMonth } from "@/period";
import { showError } from "@/notice";
import EmptyMonth from "@/operations/EmptyMonth.vue";
import { comparison, keptPercent, percentChange, sharePercent } from "@/report/story";
import { session } from "@/session";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiEmpty from "@/ui/UiEmpty.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import UiSelect from "@/ui/UiSelect.vue";

// Where the money went, told: per currency a sentence (what was spent, how
// that compares with before, what came in and what share stayed), then the
// categories largest first with a note only where there is something to say
// (a limit, spending ahead of the month, an unusual rise, money in no
// category to sort out), then where the money came from. Limits are by the
// month, so they show on a whole month only.
const router = useRouter();
const { period } = usePeriod();
const shown = computed(() => period.value ?? monthRange(localDate().slice(0, 7)));
const month = computed(() => wholeMonth(shown.value));
const compare = computed(() => comparison(shown.value, localDate()));

const report = ref<IncomeExpenseReport | null>(null);
const before = ref<IncomeExpenseReport | null>(null);
const budgets = ref<BudgetReport["budgets"]>([]);

// The currency with most accounts first, like in the sidebar.
const weight = (code: string) => store.accounts.filter((a) => a.currency === code).length;

async function load() {
  const { from, to } = compare.value?.current ?? shown.value;
  const previous = compare.value?.previous;
  try {
    const [r, p, b] = await Promise.all([
      incomeExpense(from, to),
      previous ? incomeExpense(previous.from, previous.to) : null,
      month.value ? budgetReport(month.value) : null,
    ]);
    report.value = r;
    before.value = p;
    budgets.value = b?.budgets ?? [];
  } catch (e) {
    showError(e, (code) => t("error.load", { code }));
  }
}
watch([shown, () => session.workspaceId], load, { immediate: true });

type Budget = BudgetReport["budgets"][number];
type ExpenseRow = {
  id: string | null;
  name: string;
  spent: string;
  sub: { id: string; name: string; total: string }[];
  budget?: Budget;
  // Up this much on the period before, when that is worth saying.
  rise?: number;
};

const sections = computed(() => {
  const currencies = new Set([
    ...(report.value?.currencies.map((c) => c.currency) ?? []),
    ...budgets.value.map((b) => b.currency),
  ]);
  return [...currencies]
    .toSorted((x, y) => weight(y) - weight(x))
    .map((currency) => {
      const exponent = exponentOf(currency);
      const data = report.value?.currencies.find((c) => c.currency === currency);
      const was = before.value?.currencies.find((c) => c.currency === currency);
      const ownBudgets = budgets.value.filter((b) => b.currency === currency);
      const spent = data?.expense.total ?? "0";
      const income = data?.income.total ?? "0";
      const expenses: ExpenseRow[] = (data?.expense.categories ?? []).map((c) => ({
        id: c.category_id ?? null,
        name: c.name ?? t("operation.no_category"),
        spent: c.total,
        sub: c.subcategories.map((s) => ({ id: s.category_id, name: s.name, total: s.total })),
        budget: ownBudgets.find((b) => b.category_id === c.category_id),
        rise: riseOf(
          c.total,
          spent,
          was?.expense.categories.find((x) => x.category_id === c.category_id)?.total,
          exponent,
        ),
      }));
      for (const b of ownBudgets) {
        if (!expenses.some((row) => row.id === b.category_id)) {
          expenses.push({ id: b.category_id, name: b.name, spent: "0", sub: [], budget: b });
        }
      }
      return {
        currency,
        exponent,
        spent,
        income,
        change: was ? percentChange(spent, was.expense.total, exponent) : null,
        kept: keptPercent(income, spent, exponent),
        // Ordering only: the amounts shown are the strings.
        expenses: expenses.toSorted((a, b) => Number(b.spent) - Number(a.spent)),
        incomes: data?.income.categories ?? [],
      };
    });
});

// A rise worth a note: at least 30% on before, in a category that is at least
// a twentieth of all spent (small ones swing a lot and mean little).
function riseOf(now: string, all: string, was: string | undefined, exponent: number) {
  if (!was) return undefined;
  const rise = percentChange(now, was, exponent);
  const share = sharePercent(now, all, exponent);
  return rise !== null && rise >= 30 && share !== null && share >= 5 ? rise : undefined;
}

const capital = (text: string) => text.charAt(0).toUpperCase() + text.slice(1);
const lower = (text: string) => text.charAt(0).toLowerCase() + text.slice(1);
const fmt = (date: string, options: Intl.DateTimeFormatOptions) =>
  new Intl.DateTimeFormat(locale.value, options).format(new Date(`${date}T00:00:00`));
// "За октябрь", "С 1 по 15 ноября", "С 3 октября по 20 ноября", "15 ноября".
const periodText = computed(() => {
  const c = compare.value;
  if (c?.kind === "month")
    return t("report.in_month", { month: fmt(c.current.from, { month: "long" }) });
  const { from, to } = c?.current ?? shown.value;
  if (from === to) return capital(formatDay(from, locale.value));
  const sameMonth = from.slice(0, 7) === to.slice(0, 7);
  return t("report.from_to", {
    from: sameMonth ? String(Number(from.slice(8, 10))) : formatDay(from, locale.value),
    to: formatDay(to, locale.value),
  });
});
// What the period is compared with: "за те же дни октября", "за сентябрь".
const thanText = computed(() => {
  const c = compare.value;
  if (!c) return "";
  if (c.kind === "month")
    return t("report.than_month", { month: fmt(c.previous.from, { month: "long" }) });
  const parts = new Intl.DateTimeFormat(locale.value, {
    day: "numeric",
    month: "long",
  }).formatToParts(new Date(`${c.previous.from}T00:00:00`));
  return t("report.than_days", { month: parts.find((p) => p.type === "month")?.value ?? "" });
});
const changeText = (change: number) =>
  Math.abs(change) < 3
    ? t("report.about_same", { than: thanText.value })
    : t(change < 0 ? "report.less" : "report.more", {
        percent: Math.abs(change),
        than: thanText.value,
      });

// Spending ahead of the month: more of the limit gone than of the month.
const ahead = (b: Budget) =>
  compare.value?.kind === "days" && b.percent <= 100 && b.percent > compare.value.elapsed + 10;

const uncategorized = computed(() => ({
  name: "operations",
  query: { category: "none", ...(compare.value?.current ?? shown.value) },
}));

// One currency at a time: they are never added up.
const chosen = useCurrencyChoice(computed(() => sections.value.map((s) => s.currency)));
const visible = computed(() => sections.value.find((s) => s.currency === chosen.value));

// A limit being set: in its category's row, or, for a category picked to
// get one (it may have no row yet: nothing spent), in the add row.
const editing = ref<{ currency: string; id: string; name: string; picked?: boolean } | null>(null);
const limit = ref<string | null>(null);

async function editLimit(currency: string, row: ExpenseRow) {
  if (!row.id || !month.value) return;
  editing.value = { currency, id: row.id, name: row.name };
  limit.value = row.budget?.limit ?? null;
  await nextTick();
  document.querySelector<HTMLInputElement>(".limit-edit input")?.select();
}

async function saveLimit() {
  const current = editing.value;
  editing.value = null;
  if (!current) return;
  try {
    await setBudget(current.id, current.currency, limit.value ?? "0", month.value!);
    await load();
  } catch (e) {
    showError(e, (code) => t("error.save", { code }));
  }
}

function onLimitKey(event: KeyboardEvent) {
  if (event.key === "Enter") {
    event.preventDefault();
    saveLimit();
  } else if (event.key === "Escape") {
    editing.value = null;
  }
}

const addingFor = ref<string | null>(null);
const newCategory = ref<string>();

function startAdding(currency: string) {
  addingFor.value = currency;
  newCategory.value = undefined;
}

const freeCategories = (currency: string) => {
  const section = sections.value.find((s) => s.currency === currency);
  return store.categories
    .filter((c) => c.kind === "expense" && !c.archived_at && c.parent_id === null)
    .filter((c) => !section?.expenses.some((row) => row.id === c.id && row.budget))
    .map((c) => ({ value: c.id, label: c.name }));
};

watch(newCategory, async (id) => {
  const currency = addingFor.value;
  if (!id || !currency || !month.value) return;
  addingFor.value = null;
  const name = store.categories.find((c) => c.id === id)?.name ?? "";
  editing.value = { currency, id, name, picked: true };
  limit.value = null;
  await nextTick();
  document.querySelector<HTMLInputElement>(".limit-edit input")?.focus();
});

const isEditing = (currency: string, row: ExpenseRow) =>
  !editing.value?.picked && editing.value?.id === row.id && editing.value?.currency === currency;
</script>

<template>
  <UiPageHeader>
    {{ t("nav.report") }}
    <template #actions>
      <CurrencyMenu v-model="chosen" :currencies="sections.map((s) => s.currency)" />
    </template>
  </UiPageHeader>
  <!-- Nothing written yet: what the report will be, instead of zeros. -->
  <UiEmpty
    v-if="store.hasOperations === false"
    :title="t('empty.report')"
    :text="t('empty.report_text')"
  >
    <UiButton
      variant="primary"
      @click="router.push({ name: 'operations', query: { entry: 'new' } })"
    >
      <PhPlus /> {{ t("empty.write") }}
    </UiButton>
  </UiEmpty>
  <template v-else>
    <PeriodSwitch class="report-period" />

    <EmptyMonth v-if="report && sections.length === 0" :title="t('report.empty')" />

    <section v-for="s in visible ? [visible] : []" :key="s.currency" class="currency">
      <!-- The period in a sentence or two. -->
      <p class="told">
        <template v-if="sections.length > 1">
          {{ t("report.by_accounts", { code: s.currency }) }} {{ lower(periodText) }}
        </template>
        <template v-else>{{ periodText }}</template>
        {{ t("report.you_spent") }}
        <UiMoney :value="s.spent" :currency="s.currency" :exponent="s.exponent" /><template
          v-if="s.change !== null"
        >
          — {{ changeText(s.change) }}</template
        >.
        <template v-if="/[1-9]/.test(s.income)">
          {{ t("report.came") }}
          <UiMoney :value="s.income" :currency="s.currency" :exponent="s.exponent" /><template
            v-if="s.kept !== null"
            >, {{ t("report.kept", { percent: s.kept }) }}</template
          ><template v-else> — {{ t("report.came_less") }}</template>.
        </template>
      </p>

      <h2>{{ t("report.expense") }}</h2>
      <div class="table">
        <template v-for="row in s.expenses" :key="row.id ?? 'none'">
          <div class="row expense">
            <span class="name">{{ row.name }}</span>
            <span class="note">
              <span v-if="isEditing(s.currency, row)" class="limit-edit">
                {{ t("report.limit_label") }}
                <UiAmountField
                  v-model="limit"
                  :exponent="s.exponent"
                  :currency="s.currency"
                  @keydown="onLimitKey"
                  @blur="saveLimit"
                />
              </span>
              <button
                v-else-if="row.budget"
                type="button"
                class="limit"
                :class="{ over: row.budget.remaining.startsWith('-') }"
                v-tip="t('report.change_limit')"
                @click="editLimit(s.currency, row)"
              >
                <template v-if="row.budget.remaining.startsWith('-')">
                  {{ t("report.over_by") }}
                  <UiMoney
                    :value="negate(row.budget.remaining)"
                    :currency="s.currency"
                    :exponent="s.exponent"
                    hide-code
                  />
                </template>
                <template v-else>
                  {{ t("report.left") }}
                  <UiMoney
                    :value="row.budget.remaining"
                    :currency="s.currency"
                    :exponent="s.exponent"
                    hide-code
                  />
                </template>
                {{ t("report.of") }}
                <UiMoney
                  :value="row.budget.limit"
                  :currency="s.currency"
                  :exponent="s.exponent"
                  hide-code
                /><template v-if="ahead(row.budget)">
                  — <span class="ahead">{{ t("report.ahead") }}</span></template
                >
              </button>
              <RouterLink v-else-if="!row.id" :to="uncategorized" class="sort-out">
                {{ t("report.sort_out") }} <PhArrowRight :size="12" />
              </RouterLink>
              <span v-else-if="row.rise" class="rise">
                {{ t("report.rise", { percent: row.rise }) }}
              </span>
              <button
                v-if="month && row.id && !row.budget && !isEditing(s.currency, row)"
                type="button"
                class="set-limit"
                @click="editLimit(s.currency, row)"
              >
                {{ t("report.set_limit") }}
              </button>
            </span>
            <UiMoney
              class="amount"
              :value="row.spent"
              :currency="s.currency"
              :exponent="s.exponent"
              hide-code
            />
          </div>
          <div
            v-if="row.budget"
            class="bar"
            :style="{ '--fill': `${Math.min(row.budget.percent, 100)}%` }"
            :class="{ over: row.budget.percent > 100 }"
          />
          <div v-for="sub in row.sub" :key="sub.id" class="row sub">
            <span class="name">{{ sub.name }}</span>
            <UiMoney
              class="amount"
              :value="sub.total"
              :currency="s.currency"
              :exponent="s.exponent"
              hide-code
            />
          </div>
        </template>
        <div v-if="month" class="row add">
          <span v-if="editing?.picked && editing.currency === s.currency" class="limit-edit picked">
            {{ editing.name }} · {{ t("report.limit_label") }}
            <UiAmountField
              v-model="limit"
              :exponent="s.exponent"
              :currency="s.currency"
              @keydown="onLimitKey"
              @blur="saveLimit"
            />
          </span>
          <UiSelect
            v-else-if="addingFor === s.currency"
            v-model="newCategory"
            :options="freeCategories(s.currency)"
            :placeholder="t('report.pick_category')"
          />
          <UiButton v-else variant="quiet" @click="startAdding(s.currency)">
            <PhPlus /> {{ t("report.add_limit") }}
          </UiButton>
        </div>
      </div>

      <template v-if="s.incomes.length">
        <h2>{{ t("report.income") }}</h2>
        <div class="table">
          <div v-for="row in s.incomes" :key="row.category_id ?? 'none'" class="row income-row">
            <span class="name">{{ row.name ?? t("operation.no_category") }}</span>
            <UiMoney
              class="amount income"
              :value="row.total"
              :currency="s.currency"
              :exponent="s.exponent"
              hide-code
              signed
            />
          </div>
        </div>
      </template>
    </section>
  </template>
</template>

<style scoped>
.report-period {
  margin-bottom: var(--space-5);
}
.told {
  max-width: 640px;
  margin: 0 0 var(--space-5);
  font-size: var(--text-lg);
  line-height: 1.6;
}
h2 {
  margin: var(--space-5) 0 var(--space-2);
  font-size: var(--text);
  font-weight: 600;
}
.row {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  gap: var(--space-4);
  align-items: center;
  min-height: var(--row-h);
  padding: 0 var(--space-2);
  border-bottom: 1px solid var(--rule);
}
.row.expense {
  grid-template-columns: minmax(120px, 1fr) minmax(0, 2fr) 140px;
}
.row.sub {
  grid-template-columns: minmax(0, 1fr) 140px;
  min-height: 28px;
  padding-left: var(--space-5);
  color: var(--muted);
  font-size: var(--text-sm);
}
/* The last row of a table ends it without a rule (the add row is not one). */
.table > .row:last-child,
.table > .row:has(+ .row.add),
.table > .row:has(+ .bar + .row.add) {
  border-bottom: 0;
}
.row.add {
  display: flex;
  border-bottom: 0;
  margin-left: calc(-1 * var(--space-3));
}
.row.add :deep(.trigger) {
  width: 260px;
}
.amount {
  text-align: right;
}
.note {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  min-width: 0;
  color: var(--muted);
  font-size: var(--text-sm);
}
.limit {
  padding: 2px var(--space-1);
  margin-left: calc(-1 * var(--space-1));
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: inherit;
  font: inherit;
  text-align: left;
  cursor: pointer;
}
.limit:hover {
  box-shadow: inset 0 0 0 1px var(--rule-strong);
}
.limit-edit {
  display: flex;
  align-items: center;
  gap: var(--space-2);
}
.limit-edit.picked {
  margin-left: var(--space-3);
  font-size: var(--text);
}
.limit-edit :deep(input) {
  width: 140px;
}
.ahead,
.over {
  color: var(--danger);
}
.rise {
  color: var(--fg);
}
.sort-out {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  color: var(--accent);
  text-decoration: none;
}
.sort-out:hover {
  text-decoration: underline;
}
.set-limit {
  padding: 0;
  border: 0;
  background: none;
  color: var(--muted);
  font: inherit;
  cursor: pointer;
  opacity: 0;
}
.row:hover .set-limit,
.set-limit:focus-visible {
  opacity: 1;
}
.set-limit:hover {
  color: var(--fg);
}
.bar {
  height: 2px;
  margin: -1px var(--space-2) 0;
  background: linear-gradient(to right, var(--accent) var(--fill), transparent var(--fill));
}
.bar.over {
  background: var(--danger);
}
.income {
  color: var(--income);
}
</style>
