<script setup lang="ts">
import { PhPlus } from "@phosphor-icons/vue";
import { computed, nextTick, ref, watch } from "vue";
import { useRouter } from "vue-router";
import type { BudgetReport, IncomeExpenseReport, NetWorthReport } from "@/api/types";
import PeriodSwitch from "@/PeriodSwitch.vue";
import { budgetReport, exponentOf, incomeExpense, netWorthOn, setBudget, store } from "@/data";
import { formatDay, localDate, monthRange } from "@/dates";
import { locale, t } from "@/i18n";
import { negate } from "@/money";
import { usePeriod, wholeMonth } from "@/period";
import { showError } from "@/notice";
import EmptyMonth from "@/operations/EmptyMonth.vue";
import { session } from "@/session";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiEmpty from "@/ui/UiEmpty.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import UiSelect from "@/ui/UiSelect.vue";

const router = useRouter();

// Any period; limits are by the month, so they show on a whole month only.
const { period } = usePeriod();
const shown = computed(() => period.value ?? monthRange(localDate().slice(0, 7)));
const month = computed(() => wholeMonth(shown.value));
const report = ref<IncomeExpenseReport | null>(null);
const budgets = ref<BudgetReport["budgets"]>([]);
const worth = ref<NetWorthReport | null>(null);

// The currency with most accounts first, like in the sidebar.
const weight = (code: string) => store.accounts.filter((a) => a.currency === code).length;

async function load() {
  const { from, to } = shown.value;
  try {
    // Net worth at the end of the period, or today for the current one.
    const on = to < localDate() ? to : localDate();
    const [r, b, w] = await Promise.all([
      incomeExpense(from, to),
      month.value ? budgetReport(month.value) : null,
      netWorthOn(on),
    ]);
    report.value = r;
    budgets.value = b?.budgets ?? [];
    worth.value = {
      ...w,
      currencies: w.currencies.toSorted((x, y) => weight(y.currency) - weight(x.currency)),
    };
  } catch (e) {
    showError(e, (code) => t("error.load", { code }));
  }
}
watch([shown, () => session.workspaceId], load, { immediate: true });

type ExpenseRow = {
  id: string | null;
  name: string;
  spent: string;
  sub: { id: string; name: string; total: string }[];
  budget?: BudgetReport["budgets"][number];
};

const sections = computed(() => {
  const currencies = new Set([
    ...(report.value?.currencies.map((c) => c.currency) ?? []),
    ...budgets.value.map((b) => b.currency),
  ]);
  return [...currencies].map((currency) => {
    const data = report.value?.currencies.find((c) => c.currency === currency);
    const ownBudgets = budgets.value.filter((b) => b.currency === currency);
    const expenses: ExpenseRow[] = (data?.expense.categories ?? []).map((c) => ({
      id: c.category_id ?? null,
      name: c.name ?? t("operation.no_category"),
      spent: c.total,
      sub: c.subcategories.map((s) => ({ id: s.category_id, name: s.name, total: s.total })),
      budget: ownBudgets.find((b) => b.category_id === c.category_id),
    }));
    for (const b of ownBudgets) {
      if (!expenses.some((row) => row.id === b.category_id)) {
        expenses.push({ id: b.category_id, name: b.name, spent: "0", sub: [], budget: b });
      }
    }
    return {
      currency,
      exponent: exponentOf(currency),
      expense: data?.expense.total ?? "0",
      income: data?.income.total ?? "0",
      net: data?.net ?? "0",
      expenses: expenses.toSorted((a, b) => Number(b.spent) - Number(a.spent)),
      incomes: data?.income.categories ?? [],
    };
  });
});

const editing = ref<{ currency: string; id: string } | null>(null);
const limit = ref<string | null>(null);

async function editLimit(currency: string, row: ExpenseRow) {
  if (!row.id) return;
  editing.value = { currency, id: row.id };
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
  if (!id || !currency) return;
  addingFor.value = null;
  const name = store.categories.find((c) => c.id === id)?.name ?? "";
  await editLimit(currency, { id, name, spent: "0", sub: [] });
});
</script>

<template>
  <UiPageHeader>
    {{ t("nav.report") }}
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

    <section v-if="worth?.currencies.length" class="worth">
      <h2>{{ t("report.net_worth", { date: formatDay(worth.on, locale) }) }}</h2>
      <div class="worth-grid">
        <div v-for="n in worth.currencies" :key="n.currency" class="worth-item">
          <UiMoney
            class="worth-net"
            :value="n.net"
            :currency="n.currency"
            :exponent="exponentOf(n.currency)"
          />
          <span class="muted">
            {{ t("report.assets") }}
            <UiMoney
              :value="n.assets"
              :currency="n.currency"
              :exponent="exponentOf(n.currency)"
              hide-code
            />
            · {{ t("report.liabilities") }}
            <UiMoney
              :value="n.liabilities"
              :currency="n.currency"
              :exponent="exponentOf(n.currency)"
              hide-code
            />
          </span>
        </div>
      </div>
    </section>

    <EmptyMonth v-if="report && sections.length === 0" :title="t('report.empty')" />

    <section v-for="s in sections" :key="s.currency" class="currency">
      <div class="totals">
        <div>
          <span class="muted">{{ t("report.expense") }}</span>
          <UiMoney :value="negate(s.expense)" :currency="s.currency" :exponent="s.exponent" />
        </div>
        <div>
          <span class="muted">{{ t("report.income") }}</span>
          <UiMoney
            class="income"
            :value="s.income"
            :currency="s.currency"
            :exponent="s.exponent"
            signed
          />
        </div>
        <div>
          <span class="muted">{{ t("report.net") }}</span>
          <UiMoney :value="s.net" :currency="s.currency" :exponent="s.exponent" signed />
        </div>
      </div>

      <h2>{{ t("report.expense") }}</h2>
      <p v-if="!month" class="muted note">{{ t("report.limits_monthly") }}</p>
      <div class="table" :class="{ plain: !month }">
        <div class="head expense-grid">
          <span>{{ t("report.category") }}</span>
          <span class="right">{{ t("report.spent") }}</span>
          <template v-if="month">
            <span class="right">{{ t("report.limit") }}</span>
            <span class="right">{{ t("report.left") }}</span>
          </template>
        </div>
        <template v-for="row in s.expenses" :key="row.id ?? 'none'">
          <div class="row expense-grid">
            <span>{{ row.name }}</span>
            <UiMoney
              class="right"
              :value="row.spent"
              :currency="s.currency"
              :exponent="s.exponent"
              hide-code
            />
            <span
              v-if="month"
              class="right limit"
              :class="{
                editable: row.id,
                'limit-edit': editing?.id === row.id && editing?.currency === s.currency,
              }"
              @click="editLimit(s.currency, row)"
            >
              <UiAmountField
                v-if="editing?.id === row.id && editing?.currency === s.currency"
                v-model="limit"
                :exponent="s.exponent"
                :currency="s.currency"
                @keydown="onLimitKey"
                @blur="saveLimit"
              />
              <UiMoney
                v-else-if="row.budget"
                :value="row.budget.limit"
                :currency="s.currency"
                :exponent="s.exponent"
                hide-code
              />
              <span v-else-if="row.id" class="muted add-limit">{{ t("report.set_limit") }}</span>
            </span>
            <span v-if="month" class="right">
              <template v-if="row.budget">
                <UiMoney
                  :class="{ over: row.budget.remaining.startsWith('-') }"
                  :value="row.budget.remaining"
                  :currency="s.currency"
                  :exponent="s.exponent"
                  hide-code
                />
                <small class="muted percent">{{ row.budget.percent }}%</small>
              </template>
            </span>
          </div>
          <div
            v-if="row.budget"
            class="bar"
            :style="{ '--fill': `${Math.min(row.budget.percent, 100)}%` }"
            :class="{ over: row.budget.percent > 100 }"
          />
          <div v-for="sub in row.sub" :key="sub.id" class="row sub expense-grid">
            <span>{{ sub.name }}</span>
            <UiMoney
              class="right"
              :value="sub.total"
              :currency="s.currency"
              :exponent="s.exponent"
              hide-code
            />
            <template v-if="month">
              <span />
              <span />
            </template>
          </div>
        </template>
        <div v-if="month" class="row add">
          <UiSelect
            v-if="addingFor === s.currency"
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
          <div v-for="row in s.incomes" :key="row.category_id ?? 'none'" class="row income-grid">
            <span>{{ row.name ?? t("operation.no_category") }}</span>
            <UiMoney
              class="right income"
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
.worth {
  margin-bottom: var(--space-6);
  padding-bottom: var(--space-5);
  border-bottom: 1px solid var(--rule-strong);
}
.worth h2 {
  margin-top: 0;
}
.worth-grid {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-6);
}
.worth-item {
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.worth-net {
  font-size: 24px;
  font-weight: 600;
}
.currency + .currency {
  margin-top: var(--space-6);
  padding-top: var(--space-5);
  border-top: 1px solid var(--rule-strong);
}
.totals {
  display: flex;
  gap: var(--space-6);
  margin-bottom: var(--space-5);
}
.totals > div {
  display: flex;
  flex-direction: column;
  gap: 2px;
  font-size: var(--text-lg);
  font-weight: 600;
}
.totals .muted {
  font-size: var(--text-sm);
  font-weight: 400;
}
h2 {
  margin: var(--space-5) 0 var(--space-2);
  font-size: var(--text);
  font-weight: 600;
}
.head {
  padding: 0 var(--space-2) var(--space-2);
  border-bottom: 1px solid var(--rule-strong);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 500;
}
.expense-grid,
.income-grid {
  display: grid;
  gap: var(--space-3);
  align-items: center;
}
.expense-grid {
  grid-template-columns: minmax(0, 1fr) 160px 160px 180px;
}
.income-grid,
.plain .expense-grid {
  grid-template-columns: minmax(0, 1fr) 160px;
}
.note {
  margin: calc(-1 * var(--space-2)) 0 var(--space-3);
  font-size: var(--text-sm);
}
.row {
  min-height: var(--row-h);
  padding: 0 var(--space-2);
  border-bottom: 1px solid var(--rule);
}
.row.sub {
  min-height: 28px;
  padding-left: var(--space-5);
  color: var(--muted);
  font-size: var(--text-sm);
}
.row.add {
  display: flex;
  align-items: center;
  border-bottom: 0;
  margin-left: calc(-1 * var(--space-3));
}
.row.add :deep(.trigger) {
  width: 260px;
}
.right {
  text-align: right;
}
.limit.editable {
  cursor: text;
  border-radius: var(--radius);
}
.limit.editable:not(.limit-edit):hover {
  box-shadow: inset 0 0 0 1px var(--rule-strong);
}
.add-limit {
  font-size: var(--text-sm);
  opacity: 0;
}
.row:hover .add-limit {
  opacity: 1;
}
.bar {
  height: 2px;
  margin: -1px var(--space-2) 0;
  background: linear-gradient(to right, var(--accent) var(--fill), transparent var(--fill));
}
.bar.over {
  background: var(--danger);
}
.over {
  color: var(--danger);
}
.percent {
  display: inline-block;
  min-width: 40px;
  margin-left: var(--space-2);
}
.income {
  color: var(--income);
}
.muted {
  color: var(--muted);
}
</style>
