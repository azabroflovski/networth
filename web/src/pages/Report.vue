<script setup lang="ts">
import { PhArrowRight, PhDotsThree, PhPlus } from "@phosphor-icons/vue";
import { computed, nextTick, ref, watch } from "vue";
import { RouterLink, useRouter } from "vue-router";
import type { BudgetReport, IncomeExpenseReport } from "@/api/types";
import PeriodSwitch from "@/PeriodSwitch.vue";
import CurrencyMenu from "@/CurrencyMenu.vue";
import { mostAccountsFirst, useCurrencyChoice } from "@/currencyChoice";
import { ask } from "@/confirm";
import { budgetReport, exponentOf, incomeExpense, setBudget, store } from "@/data";
import { formatDay, formatMonthSince, localDate, monthRange } from "@/dates";
import { locale, t } from "@/i18n";
import { negate } from "@/money";
import { usePeriod, wholeMonth } from "@/period";
import { showError } from "@/notice";
import EmptyMonth from "@/operations/EmptyMonth.vue";
import { aheadOfMonth, comparison, keptPercent, percentChange, sharePercent } from "@/report/story";
import { session } from "@/session";
import UiBadge from "@/ui/UiBadge.vue";
import UiButton from "@/ui/UiButton.vue";
import UiEmpty from "@/ui/UiEmpty.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import UiSelect from "@/ui/UiSelect.vue";

// Where the money went, told: per currency a sentence (what was spent, how
// that compares with before, what came in and what share stayed), then the
// categories largest first; one with a limit says so beside its name and
// shows it by its spending ("650 000 / 500 000") with a bar, and a note only to warn or explain (over the
// limit, spending ahead of the month, an unusual rise, money in no
// category to sort out), then where the money came from. Limits are by the
// month, so they show on a whole month only. A row does nothing on a click
// (easy to hit by accident); its ⋯, always in sight, sets, changes or ends the limit in place,
// or opens the category's own page.
const router = useRouter();
const { period } = usePeriod();
const shown = computed(() => period.value ?? monthRange(localDate().slice(0, 7)));
const month = computed(() => wholeMonth(shown.value));
const compare = computed(() => comparison(shown.value, localDate()));

const report = ref<IncomeExpenseReport | null>(null);
const before = ref<IncomeExpenseReport | null>(null);
const budgets = ref<BudgetReport["budgets"]>([]);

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
  return mostAccountsFirst([...currencies], (c) => c).map((currency) => {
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
  compare.value?.kind === "days" && aheadOfMonth(b.percent, compare.value.elapsed);

const categoryLink = (id: string) => ({
  name: "category",
  params: { id },
  query: chosen.value ? { currency: chosen.value } : {},
});
const uncategorized = computed(() => ({
  name: "operations",
  query: { category: "none", ...(compare.value?.current ?? shown.value) },
}));

// One currency at a time: they are never added up.
const chosen = useCurrencyChoice(computed(() => sections.value.map((s) => s.currency)));
const visible = computed(() => sections.value.find((s) => s.currency === chosen.value));

// A limit being set in place: in its row, or in the add row for a category
// picked there (it may have no row: nothing spent yet). From the shown month
// on, monthly, as the words beside the field say.
const editing = ref<{ id: string; name: string; picked?: boolean } | null>(null);
const limit = ref<string | null>(null);

async function editLimit(row: { id: string; name: string; budget?: Budget }, picked = false) {
  editing.value = { id: row.id, name: row.name, picked };
  limit.value = row.budget?.limit ?? null;
  await nextTick();
  document.querySelector<HTMLInputElement>(".limit-field input")?.select();
}
async function saveLimit() {
  const current = editing.value;
  editing.value = null;
  if (!current || !limit.value || !/[1-9]/.test(limit.value)) return;
  await writeLimit(current.id, limit.value);
}
async function endLimit(id: string) {
  const sure = await ask({
    title: t("category.end_title"),
    text: t("category.end_text"),
    confirm: t("category.end"),
  });
  if (sure) await writeLimit(id, "0");
}
async function writeLimit(id: string, amount: string) {
  try {
    await setBudget(id, chosen.value, amount, month.value!);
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
const limitMonth = computed(() => (month.value ? formatMonthSince(month.value, locale.value) : ""));

// What a row's ⋯ offers: the limit (on a whole month), the category's page.
function rowMenu(row: ExpenseRow): MenuItem[] {
  if (!row.id)
    return [{ label: t("report.sort_out"), select: () => router.push(uncategorized.value) }];
  const id = row.id;
  return [
    ...(month.value
      ? [
          {
            label: row.budget ? t("report.change_limit") : t("category.set_limit"),
            select: () => editLimit({ id, name: row.name, budget: row.budget }),
          },
          ...(row.budget ? [{ label: t("category.end"), select: () => endLimit(id) }] : []),
        ]
      : []),
    { label: t("report.open_category"), select: () => router.push(categoryLink(id)) },
  ];
}

const adding = ref(false);
const newCategory = ref<string>();
const freeCategories = computed(() =>
  store.categories
    .filter((c) => c.kind === "expense" && !c.archived_at && c.parent_id === null)
    .filter((c) => !visible.value?.expenses.some((row) => row.id === c.id && row.budget))
    .map((c) => ({ value: c.id, label: c.name })),
);
watch(newCategory, (id) => {
  if (!id) return;
  adding.value = false;
  newCategory.value = undefined;
  editLimit({ id, name: store.categories.find((c) => c.id === id)?.name ?? "" }, true);
});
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
      <!-- Which accounts it is about, when there is a choice, then the period
           in a sentence or two. -->
      <p v-if="sections.length > 1" class="scope">
        {{ t("currency.accounts_in", { code: s.currency }) }}
      </p>
      <p class="told">
        {{ periodText }} {{ t("report.you_spent") }}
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
        <div v-for="row in s.expenses" :key="row.id ?? 'none'" class="item">
          <div class="line">
            <!-- The category, and beside it, quieter, that it has a limit (the amount
                 is by the spending on the right). -->
            <span class="name">
              {{ row.name }}
              <UiBadge v-if="row.budget" class="has-limit">{{ t("report.has_limit") }}</UiBadge>
            </span>
            <!-- Spent, and beside it the limit, quieter: "650 000 / 500 000". -->
            <span class="amount">
              <UiMoney :value="row.spent" :currency="s.currency" :exponent="s.exponent" hide-code />
              <span
                v-if="row.budget"
                class="of-limit"
                :class="{ over: row.budget.remaining.startsWith('-') }"
              >
                /
                <UiMoney
                  :value="row.budget.limit"
                  :currency="s.currency"
                  :exponent="s.exponent"
                  hide-code
                />
              </span>
            </span>
            <UiMenu
              :items="rowMenu(row)"
              align="end"
              class="more"
              :aria-label="t('report.actions')"
            >
              <PhDotsThree />
            </UiMenu>
          </div>
          <div
            v-if="row.budget && editing?.id !== row.id"
            class="bar"
            :style="{ '--fill': `${Math.min(row.budget.percent, 100)}%` }"
            :class="{ over: row.budget.percent > 100 }"
          />
          <!-- The limit set in place, or what there is to say. -->
          <p v-if="editing && !editing.picked && editing.id === row.id" class="note limit-field">
            {{ t("category.limit") }}
            <UiAmountField
              v-model="limit"
              :exponent="s.exponent"
              :currency="s.currency"
              @keydown="onLimitKey"
              @blur="saveLimit"
            />
            {{ t("report.limit_from", { month: limitMonth }) }}
          </p>
          <!-- Under a limit, only a warning, right under the amounts it is about:
               over it, or ahead of the month. -->
          <p v-else-if="row.budget?.remaining.startsWith('-')" class="note over warn">
            {{ t("report.over_by") }}
            <UiMoney
              :value="negate(row.budget.remaining)"
              :currency="s.currency"
              :exponent="s.exponent"
              hide-code
            />
          </p>
          <p v-else-if="row.budget && ahead(row.budget)" class="note ahead warn">
            {{ t("report.ahead") }}
          </p>
          <p v-else-if="!row.id" class="note">
            {{ t("report.no_category_note") }} ·
            <RouterLink :to="uncategorized" class="sort-out">
              {{ t("report.sort_out") }} <PhArrowRight :size="12" />
            </RouterLink>
          </p>
          <p v-else-if="row.rise" class="note rise">
            {{ t("report.rise", { percent: row.rise }) }}
          </p>
          <div v-for="sub in row.sub" :key="sub.id" class="line sub">
            <span class="name">{{ sub.name }}</span>
            <UiMoney
              class="amount"
              :value="sub.total"
              :currency="s.currency"
              :exponent="s.exponent"
              hide-code
            />
            <span />
          </div>
        </div>
        <div v-if="month" class="add">
          <p v-if="editing?.picked" class="note limit-field">
            {{ editing.name }} · {{ t("category.limit") }}
            <UiAmountField
              v-model="limit"
              :exponent="s.exponent"
              :currency="s.currency"
              @keydown="onLimitKey"
              @blur="saveLimit"
            />
            {{ t("report.limit_from", { month: limitMonth }) }}
          </p>
          <UiSelect
            v-else-if="adding"
            v-model="newCategory"
            :options="freeCategories"
            :placeholder="t('report.pick_category')"
          />
          <UiButton v-else variant="quiet" @click="adding = true">
            <PhPlus /> {{ t("report.add_limit") }}
          </UiButton>
        </div>
      </div>

      <template v-if="s.incomes.length">
        <h2>{{ t("report.income") }}</h2>
        <div class="table">
          <div v-for="row in s.incomes" :key="row.category_id ?? 'none'" class="line">
            <span class="name">{{ row.name ?? t("operation.no_category") }}</span>
            <UiMoney
              class="amount income"
              :value="row.total"
              :currency="s.currency"
              :exponent="s.exponent"
              hide-code
              signed
            />
            <UiMenu
              v-if="row.category_id"
              :items="[
                {
                  label: t('report.open_category'),
                  select: () => router.push(categoryLink(row.category_id!)),
                },
              ]"
              align="end"
              class="more"
              :aria-label="t('report.actions')"
            >
              <PhDotsThree />
            </UiMenu>
            <span v-else />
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
.scope {
  margin: 0 0 var(--space-1);
  color: var(--muted);
  font-size: var(--text-sm);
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
/* One narrow column, read like the sentence above it: the name and its
   amount close, a note and a limit's bar under the name. */
.table {
  max-width: 640px;
}
.item {
  border-bottom: 1px solid var(--rule);
}
.item:last-child,
.item:has(+ .add) {
  border-bottom: 0;
}
.line {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto 28px;
  gap: var(--space-3);
  align-items: center;
  min-height: var(--row-h);
  padding: 0 0 0 var(--space-2);
}
.table > .line {
  border-bottom: 1px solid var(--rule);
}
.table > .line:last-child {
  border-bottom: 0;
}
.line.sub {
  min-height: 28px;
  padding-left: var(--space-5);
  color: var(--muted);
  font-size: var(--text-sm);
}
.amount {
  text-align: right;
  white-space: nowrap;
}
.of-limit {
  margin-left: var(--space-1);
  color: var(--muted);
}
.has-limit {
  margin-left: var(--space-2);
  vertical-align: 1px;
}
.more {
  display: inline-grid;
  place-items: center;
  width: 28px;
  height: 28px;
  border-radius: var(--radius);
  color: var(--muted);
}
.more:hover {
  background: var(--hover);
  color: var(--fg);
}
.note {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0 var(--space-1);
  margin: 0;
  padding: 2px var(--space-2) var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
}
/* Under the amount and its limit, clear of the ⋯ column. */
.note.warn {
  justify-content: flex-end;
  padding-right: calc(28px + var(--space-3));
}
.limit-field :deep(input) {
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
.add {
  margin-top: var(--space-2);
}
.add .note {
  padding-left: 0;
}
.bar {
  height: 2px;
  margin: 0 var(--space-2);
  background: linear-gradient(to right, var(--accent) var(--fill), var(--rule) var(--fill));
}
.bar.over {
  background: var(--danger);
}
.income {
  color: var(--income);
}
</style>
