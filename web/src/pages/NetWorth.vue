<script setup lang="ts">
import { PhArrowRight } from "@phosphor-icons/vue";
import { computed, ref, watch } from "vue";
import { RouterLink } from "vue-router";
import type { Account, IncomeExpenseReport, NetWorthReport } from "@/api/types";
import CurrencyMenu from "@/CurrencyMenu.vue";
import { useCurrencyChoice } from "@/currencyChoice";
import { balancesOn, exponentOf, incomeExpense, netWorthHistory, store } from "@/data";
import { formatDay, localDate, monthRange, shiftMonth } from "@/dates";
import { locale, t } from "@/i18n";
import { negate, sumDecimals, toDecimal, toMinor } from "@/money";
import { newAccountDialog } from "@/NewAccountDialog.vue";
import { showError } from "@/notice";
import TrendChart from "@/networth/TrendChart.vue";
import { change, cushion, monthlyAverage, series } from "@/networth/trend";
import { LIABILITY_TYPES } from "@/operations/rows";
import { session } from "@/session";
import UiAddButton from "@/ui/UiAddButton.vue";
import UiEmpty from "@/ui/UiEmpty.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";

// From "how much" to "why", in one currency at a time (never added up): the
// total and its change since the month began, the line by month with its
// average, and the month told (earned, spent, how the total moved, the share
// of income kept, the months of spending the accounts hold). A month picked
// on the line shows the page at that month's end.
const history = ref<NetWorthReport[]>([]);
// The month picked on the line, an index into `history`; null: today.
const picked = ref<number | null>(null);
const point = computed(() => history.value[picked.value ?? history.value.length - 1] ?? null);
const on = computed(() => point.value?.on ?? localDate());
const past = computed(() => picked.value !== null);
const upTo = computed(() => history.value.slice(0, (picked.value ?? history.value.length - 1) + 1));
const month = computed(() => monthRange(on.value.slice(0, 7)));

const accounts = ref<Account[]>([]);
// Income and spending from the month's start to `on`.
const flow = ref<IncomeExpenseReport | null>(null);
// Spending of the full months before `on`'s own, for the cushion.
const spent = ref<{ months: number; byCurrency: Map<string, string> } | null>(null);

const fail = (e: unknown) => showError(e, (code) => t("error.load", { code }));

watch(
  [() => session.workspaceId, () => store.accounts],
  async () => {
    history.value = await netWorthHistory(localDate()).catch((e) => (fail(e), []));
  },
  { immediate: true },
);
watch(
  [on, history],
  async () => {
    if (!history.value.length) return;
    try {
      [accounts.value, flow.value] = await Promise.all([
        balancesOn(on.value),
        incomeExpense(month.value.from, on.value),
      ]);
      spent.value = await spentBefore(on.value);
    } catch (e) {
      fail(e);
    }
  },
  { immediate: true },
);

// Up to three full months before `day`'s own, those with money in them.
async function spentBefore(day: string) {
  const withMoney = Math.max(0, ...currencies.value.map((c) => series(upTo.value, c).length));
  const months = Math.min(3, withMoney - 1);
  if (months < 1) return null;
  const own = day.slice(0, 7);
  const { from } = monthRange(shiftMonth(own, -months));
  const { to } = monthRange(shiftMonth(own, -1));
  const report = await incomeExpense(from, to);
  return {
    months,
    byCurrency: new Map(report.currencies.map((c) => [c.currency, c.expense.total])),
  };
}

// The currency with most accounts first, as in the sidebar and the report.
const weight = (code: string) => accounts.value.filter((a) => a.currency === code).length;
const currencies = computed(() =>
  (point.value?.currencies ?? []).map((c) => c.currency).toSorted((x, y) => weight(y) - weight(x)),
);

type Part = "mine" | "owe" | "owed";
// The amount as it counts towards net worth: what I owe is below zero.
const signed = (a: Account) => (LIABILITY_TYPES.has(a.type) ? negate(a.balance) : a.balance);
const partOf = (a: Account): Part => {
  if (a.type === "person") return a.balance.startsWith("-") ? "owe" : "owed";
  return LIABILITY_TYPES.has(a.type) ? "owe" : "mine";
};
function partsOf(currency: string) {
  const sums: Record<Part, string[]> = { mine: [], owe: [], owed: [] };
  for (const a of accounts.value) if (a.currency === currency) sums[partOf(a)].push(signed(a));
  return {
    mine: sumDecimals(sums.mine),
    owe: sumDecimals(sums.owe),
    owed: sumDecimals(sums.owed),
  };
}

// One currency at a time: they are never added up.
const chosen = useCurrencyChoice(currencies);

const figures = computed(() =>
  currencies.value.map((currency) => {
    const exponent = exponentOf(currency);
    const line = series(history.value, currency);
    const delta = change(series(upTo.value, currency), exponent);
    const parts = partsOf(currency);
    const out = spent.value?.byCurrency.get(currency);
    return {
      currency,
      exponent,
      net: point.value?.currencies.find((c) => c.currency === currency)?.net ?? "0",
      change: delta,
      parts,
      cushion: out && spent.value ? cushion(parts.mine, out, spent.value.months, exponent) : null,
      line,
      // The picked month, as an index into this currency's line.
      at: picked.value === null ? null : line.findIndex((p) => p.on === on.value),
      average: monthlyAverage(line, exponent),
      why: delta === null ? null : whyOf(currency, delta, exponent),
    };
  }),
);

// The month's change as income less spending, and the rest: debts, account
// checks, new accounts, all that is not income or spending.
function whyOf(currency: string, delta: string, exponent: number) {
  const c = flow.value?.currencies.find((x) => x.currency === currency);
  const income = c?.income.total ?? "0";
  const expense = c?.expense.total ?? "0";
  const inMinor = toMinor(income, exponent);
  const outMinor = toMinor(expense, exponent);
  const rest = toMinor(delta, exponent) - inMinor + outMinor;
  return {
    income,
    expense,
    rest: toDecimal(rest, exponent),
    moved: inMinor > 0n || outMinor > 0n,
    // The share of income not spent, when there was income and some stayed.
    kept: inMinor > outMinor ? Number(((inMinor - outMinor) * 100n) / inMinor) : null,
  };
}

function pick(line: { on: string }[], index: number) {
  const at = history.value.findIndex((p) => p.on === line[index]?.on);
  picked.value = at < 0 || at === history.value.length - 1 ? null : at;
}

const nonzero = (amount: string) => /[1-9]/.test(amount);
const monthStart = computed(() => formatDay(month.value.from, locale.value));
const tenths = (n: number) =>
  new Intl.NumberFormat(locale.value, { maximumFractionDigits: 1 }).format(n);
const cushionText = (months: number) =>
  months >= 120 ? t("networth.cushion_long") : t("networth.cushion", { months: tenths(months) });
const reportLink = computed(() => ({
  name: "report",
  query: { from: month.value.from, to: on.value },
}));

const noAccounts = computed(() => !store.accounts.some((a) => !a.person_id));
</script>

<template>
  <UiPageHeader>
    {{ t("nav.networth") }}
    <template #subtitle>{{
      currencies.length > 1 ? t("networth.subtitle_in", { code: chosen }) : t("networth.subtitle")
    }}</template>
    <template #actions>
      <CurrencyMenu v-model="chosen" :currencies="currencies" />
    </template>
  </UiPageHeader>

  <UiEmpty v-if="noAccounts" :title="t('empty.networth')" :text="t('empty.networth_text')">
    <UiAddButton :label="t('empty.add_account')" @click="newAccountDialog.open = true" />
  </UiEmpty>

  <template v-else>
    <p v-if="past" class="past">
      {{ t("networth.on_date", { date: formatDay(on, locale) }) }}
      <button type="button" @click="picked = null">{{ t("networth.back_to_today") }}</button>
    </p>

    <section class="figures">
      <div
        v-for="f in figures.filter((x) => x.currency === chosen)"
        :key="f.currency"
        class="figure"
      >
        <UiMoney class="net" :value="f.net" :currency="f.currency" :exponent="f.exponent" />
        <span
          v-if="f.change"
          class="change"
          :class="{ down: f.change.startsWith('-'), still: !nonzero(f.change) }"
        >
          <UiMoney
            signed
            :value="f.change"
            :currency="f.currency"
            :exponent="f.exponent"
            hide-code
          />
          {{ t("networth.since", { date: monthStart }) }}
        </span>

        <!-- Where the change came from, right under it: in and out, the
             rest, then what share of income stayed. -->
        <div v-if="f.why && f.change" class="story">
          <p v-if="f.why.moved" class="told">
            {{ t("networth.earned") }}
            <UiMoney :value="f.why.income" :currency="f.currency" :exponent="f.exponent" />
            {{ t("networth.and_spent") }}
            <UiMoney :value="f.why.expense" :currency="f.currency" :exponent="f.exponent" />.
            <template v-if="nonzero(f.why.rest)">
              {{ t("networth.also") }}
              <UiMoney signed :value="f.why.rest" :currency="f.currency" :exponent="f.exponent" />
              {{ t("networth.rest_is") }}
            </template>
          </p>
          <p v-else class="told">{{ t("networth.no_flow") }}</p>
          <p class="facts">
            <template v-if="f.why.kept !== null">
              {{ t("networth.kept", { percent: f.why.kept }) }} ·
            </template>
            <template v-if="f.cushion !== null && spent">
              <span v-tip="t('networth.cushion_hint', { months: spent.months })">{{
                cushionText(f.cushion)
              }}</span>
              ·
            </template>
            <RouterLink :to="reportLink" class="to-report">
              {{ t("networth.to_report") }} <PhArrowRight :size="12" />
            </RouterLink>
          </p>
        </div>

        <!-- The long run: the line by month, its average as its title. -->
        <template v-if="f.line.length > 1">
          <p class="average">
            {{ t("networth.by_month")
            }}<template v-if="f.average">
              · {{ t("networth.average") }}
              <UiMoney
                signed
                :value="f.average.amount"
                :currency="f.currency"
                :exponent="f.exponent"
                hide-code
              />
              {{ t("networth.average_over", { months: f.average.months }) }}</template
            >
          </p>
          <TrendChart
            class="chart"
            :points="f.line"
            :currency="f.currency"
            :exponent="f.exponent"
            :selected="f.at"
            @select="(i: number) => pick(f.line, i)"
          />
        </template>
      </div>
    </section>
  </template>
</template>

<style scoped>
.past {
  display: flex;
  gap: var(--space-2);
  margin: calc(-1 * var(--space-2)) 0 var(--space-4);
  color: var(--muted);
}
.past button {
  padding: 0;
  border: 0;
  background: none;
  color: var(--accent);
  font: inherit;
  cursor: pointer;
}
.past button:hover {
  text-decoration: underline;
}

.figure {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}
.net {
  font-size: 28px;
  font-weight: 600;
}
.change {
  color: var(--income);
}
.change.down {
  color: var(--danger);
}
.change.still {
  color: var(--muted);
}
.average {
  margin: var(--space-6) 0 0;
  font-size: var(--text-sm);
  font-weight: 500;
}
.chart {
  margin-top: var(--space-2);
}
.story {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
  max-width: 640px;
  margin-top: var(--space-3);
}
.told {
  margin: 0;
  line-height: 1.6;
}
.facts {
  margin: 0;
  color: var(--muted);
  font-size: var(--text-sm);
}
.to-report {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  align-self: flex-start;
  margin-top: var(--space-2);
  color: var(--accent);
  font-size: var(--text-sm);
  text-decoration: none;
}
.to-report:hover {
  text-decoration: underline;
}
</style>
