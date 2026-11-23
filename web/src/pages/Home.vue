<script setup lang="ts">
import { useRoute } from "vue-router";
import { computed, onMounted, onUnmounted, ref, watch } from "vue";
import { isOpenOwn } from "@/accounts/own";
import type { Total, Transaction } from "@/lib/api/types";
import Composer from "@/composer/Composer.vue";
import Estimate from "@/rates/Estimate.vue";
import { mainCurrency, mostAccountsFirst } from "@/rates/choice";
import { incomeExpense, netWorthOn, netWorthTotalIn } from "@/workspace/reports";
import { recentTransactions } from "@/workspace/transactions";
import { store } from "@/workspace/store";
import { formatMonthOf, localDate, monthRange, shiftMonth } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { isZero, negate, sumDecimals, typedAmount } from "@/lib/money";
import { money } from "@/lib/money/show";
import { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import { failedToLoad } from "@/ui/notice";
import { toRow } from "@/transactions/rows";
import { categoryName } from "@/transactions/options";
import { againTexts, dayText } from "@/composer/describe";
import UiMoney from "@/ui/UiMoney.vue";
import { inlineField } from "@/command/palette";
import DueLine from "@/recurring/DueLine.vue";
import Soon from "@/recurring/Soon.vue";
import { session } from "@/app/session";
import UiAddButton from "@/ui/UiAddButton.vue";
import UiCallout from "@/ui/UiCallout.vue";
import UiEmpty from "@/ui/UiEmpty.vue";

// The home page opens on how much there is and is the box to write or find
// anything. On top, quietly, "your net worth" over the figure, large: one
// estimated figure with several currencies (a click tells what it is made
// of), else the currency with most accounts, the others in a line under it;
// then how it moved this month and what the month took, a way to the report.
// Under it the box, the payments due (a click pays one in the box) and the
// latest few operations. The rest is on its pages.
const route = useRoute();
const field = ref<InstanceType<typeof Composer>>();

onMounted(() => {
  inlineField.value = field.value ?? null;
  // Not on a phone: the keyboard would cover the page as it opens.
  if (matchMedia("(pointer: fine)").matches) field.value?.focus();
});
onUnmounted(() => (inlineField.value = null));

const hasAccount = computed(() => store.accounts.some(isOpenOwn));
const baseCurrency = computed(
  () => session.workspaces.find((w) => w.id === session.workspaceId)?.base_currency ?? "USD",
);

// Net worth per currency, the currency with most accounts first; one with
// nothing in it or owed is left out.
const worth = computed(() =>
  mostAccountsFirst(
    store.netWorth.filter((c) => !isZero(c.assets) || !isZero(c.liabilities)),
    (c) => c.currency,
  ),
);

// With several currencies, all of it estimated in one: the base currency,
// or another picked here (kept in this browser, per workspace).
const totalKey = computed(() => `networth.totalIn.${session.workspaceId}`);
const picked = ref<string | null>(null);
watch(
  totalKey,
  (key) => {
    try {
      picked.value = localStorage.getItem(key);
    } catch {
      picked.value = null;
    }
  },
  { immediate: true },
);
const totalIn = computed(() => picked.value ?? store.netWorthTotal?.currency ?? "");
const otherTotal = ref<Total | null>(null);
watch(
  [totalIn, () => store.netWorthTotal],
  async ([currency, total]) => {
    otherTotal.value = null;
    if (!total || !currency || currency === total.currency) return;
    otherTotal.value = await netWorthTotalIn(currency).catch(() => null);
  },
  { immediate: true },
);
const total = computed(() =>
  totalIn.value === store.netWorthTotal?.currency ? store.netWorthTotal : otherTotal.value,
);
// One figure when there is a rate for every currency; else each apart.
const estimated = computed(
  () => worth.value.length > 1 && !!total.value && !total.value.missing.length,
);
// Currencies with no rate to the base one, left out of the one figure.
const unrated = computed(() => store.netWorthTotal?.missing ?? []);
const totalCurrencies = computed(() =>
  [...new Set([store.netWorthTotal?.currency ?? "", ...worth.value.map((c) => c.currency)])].filter(
    Boolean,
  ),
);
function showIn(currency: string) {
  picked.value = currency === store.netWorthTotal?.currency ? null : currency;
  try {
    if (picked.value) localStorage.setItem(totalKey.value, picked.value);
    else localStorage.removeItem(totalKey.value);
  } catch {
    // Not kept: the choice holds until the page is left.
  }
}

// The month is told in the currency of the figure above when it is one
// estimate, else in the first currency.
const monthIn = computed(() => (estimated.value ? total.value!.currency : undefined));

// What this month took so far, the net worth when it began, and the latest
// operations to write again; again after anything is written.
const spent = ref<{ currency: string; amount: string }[]>([]);
const before = ref<{ currency: string; net: string }[] | null>(null);
const recent = ref<Transaction[]>([]);
async function load() {
  const month = localDate().slice(0, 7);
  const { from } = monthRange(month);
  try {
    const into = monthIn.value;
    const [report, start, latest] = await Promise.all([
      incomeExpense(from, localDate(), undefined, into),
      netWorthOn(monthRange(shiftMonth(month, -1)).to, undefined, into),
      recentTransactions(8),
    ]);
    spent.value = report.currencies.map((c) => ({ currency: c.currency, amount: c.expense.total }));
    before.value = start.currencies;
    recent.value = latest;
  } catch (e) {
    failedToLoad(e);
  }
}
watch([() => store.netWorth, monthIn, () => session.workspaceId], load, { immediate: true });

// How the net worth moved since the month began and what was spent, in the
// currency of the figure above.
const month = computed(() => {
  const first = monthIn.value
    ? { currency: monthIn.value, net: total.value?.amount ?? "0" }
    : worth.value[0];
  if (!first || !before.value) return null;
  const { currency } = first;
  const was = before.value.find((c) => c.currency === currency)?.net ?? "0";
  const moved = sumDecimals([first.net, negate(was)]);
  const amount = spent.value.find((s) => s.currency === currency)?.amount;
  // The currency is the figure's above.
  const spentText = amount && !isZero(amount) ? money(amount, currency, { code: false }) : "";
  if (isZero(moved) && !spentText) return null;
  return {
    name: formatMonthOf(localDate().slice(0, 7), locale.value),
    change: isZero(moved) ? "" : money(moved, currency, { sign: "always", code: false }),
    up: !moved.startsWith("-"),
    spent: spentText,
  };
});

// What was written lately, as it would be typed again.
const again = computed(() => againTexts(recent.value));

// The latest few operations, quietly: what, when and where, how much; the
// one just written is marked for a moment.
const latest = computed(() =>
  recent.value.slice(0, 4).map((tx) => {
    const row = toRow(tx);
    const categories = row.categoryIds.map(categoryName).filter(Boolean).join(", ");
    return {
      id: tx.id,
      label: row.description ?? (categories || t(`type.${row.type}`)),
      hint: [dayText(row.date), row.account].filter(Boolean).join(" · "),
      money: row.money,
      signed: row.signed,
      fresh: store.fresh.includes(tx.id),
    };
  }),
);
</script>

<template>
  <div class="home">
    <header class="hello">
      <h1 class="hello-title">{{ t("home.networth_title") }}</h1>
      <p v-if="estimated && total" class="hello-worth">
        <Estimate :total="total" :options="totalCurrencies" :on="localDate()" @in="showIn" />
      </p>
      <template v-else-if="worth[0]">
        <RouterLink v-tip="t('networth.subtitle')" :to="{ name: 'report' }" class="hello-worth">
          <UiMoney :value="worth[0].net" :currency="worth[0].currency" />
        </RouterLink>
        <p v-if="worth.length > 1" class="hello-rest">
          {{
            worth
              .slice(1)
              .map((c) => money(c.net, c.currency))
              .join(" · ")
          }}
        </p>
      </template>
      <!-- No account yet: zero in the workspace's currency, quiet, and what
           the figure will be, so it does not read as "you have nothing". -->
      <template v-else>
        <p class="hello-worth empty">
          <UiMoney value="0" :currency="baseCurrency" />
        </p>
        <p class="hello-month">{{ t("home.worth_empty") }}</p>
      </template>
      <RouterLink v-if="month" :to="{ name: 'report' }" class="hello-month">
        <template v-if="month.change">
          <span :class="month.up ? 'up' : 'down'">{{ month.change }}</span>
          {{ t("home.since", { month: month.name })
          }}<template v-if="month.spent">
            · {{ t("home.spent_short", { money: month.spent }) }}</template
          >
        </template>
        <template v-else>{{ t("home.spent", { month: month.name, money: month.spent }) }}</template>
      </RouterLink>
    </header>

    <Composer ref="field" :placeholder="t('home.placeholder')" :recent="again" />

    <UiEmpty
      v-if="!hasAccount"
      :title="t('empty.transactions')"
      :text="t('empty.transactions_no_account')"
    >
      <UiAddButton :label="t('empty.add_account')" @click="newAccountDialog.open = true" />
    </UiEmpty>
    <!-- What is waiting and what comes this week: two sentences of one
         short paragraph, not two blocks. -->
    <div v-else class="home-due">
      <DueLine />
      <Soon />
    </div>

    <!-- The net worth is told by currency for want of a rate: say how to
         make it one figure. -->
    <UiCallout
      v-if="worth.length > 1 && unrated.length"
      :action="t('callout.add_rate')"
      :to="{ query: { ...route.query, settings: 'rates' } }"
    >
      {{ t("callout.no_rate_home", { codes: unrated.join(", ") }) }}
    </UiCallout>

    <section v-if="hasAccount && latest.length" class="latest">
      <div class="latest-head">
        <h2 class="latest-title">{{ t("home.latest") }}</h2>
        <RouterLink :to="{ name: 'transactions' }" class="latest-all">
          {{ t("nav.all_transactions") }} →
        </RouterLink>
      </div>
      <RouterLink
        v-for="row in latest"
        :key="row.id"
        :to="{ name: 'transactions', query: { op: row.id } }"
        class="latest-row"
        :class="{ fresh: row.fresh }"
      >
        <span class="latest-what">
          <span class="latest-label">{{ row.label }}</span>
          <span class="latest-hint">{{ row.hint }}</span>
        </span>
        <UiMoney
          format="full"
          :value="row.money.amount"
          :currency="row.money.currency"
          :sign="row.signed ? 'always' : 'auto'"
          :code="row.money.currency !== mainCurrency"
        />
      </RouterLink>
    </section>
  </div>
</template>

<style scoped>
.home {
  display: flex;
  flex-direction: column;
  gap: var(--space-4);
  max-width: 640px;
  margin: 0 auto;
  padding-top: 22vh;
}
.hello {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--space-1);
  margin-bottom: var(--space-2);
  text-align: center;
}
/* Only names the figure under it. */
.hello-title {
  margin: 0;
  color: var(--muted);
  font-size: var(--text);
  font-weight: 400;
}
.hello-worth {
  margin: 0;
  color: var(--fg);
  font-size: var(--text-figure);
  letter-spacing: var(--tracking-tight);
  font-weight: 600;
  letter-spacing: -0.02em;
  line-height: 1.2;
  text-decoration: none;
}
.hello-worth :deep(.code) {
  font-size: 0.45em;
  font-weight: 400;
}
.hello-rest {
  margin: 0;
  font-variant-numeric: tabular-nums;
}
.hello-worth.empty {
  color: var(--muted);
}
.hello-month {
  padding: 2px var(--space-2);
  border-radius: var(--radius);
  color: var(--muted);
  font-size: var(--text-sm);
  text-decoration: none;
  text-wrap: balance;
}
.hello-month:hover {
  background: var(--hover);
}
.up {
  color: var(--income);
}
.down {
  color: var(--danger);
}
.home-due {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--space-2);
  text-align: center;
}
.home-due:empty {
  display: none;
}
/* The latest operations: rows with no lines between them, rounded like the
   field, lit on hover. */
.latest {
  display: flex;
  flex-direction: column;
  margin-top: var(--space-4);
}
.latest-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: var(--space-1);
  padding-left: var(--space-3);
}
.latest-title {
  margin: 0;
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: normal;
}
.latest-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  padding: var(--space-2) var(--space-3);
  border-radius: var(--radius-lg);
  color: inherit;
  text-decoration: none;
}
.latest-row:hover,
.latest-row.fresh {
  background: var(--hover);
}
.latest-what {
  display: flex;
  flex-direction: column;
  min-width: 0;
}
.latest-label,
.latest-hint {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.latest-hint {
  color: var(--secondary);
  font-size: var(--text-meta);
}
.latest-all {
  padding: var(--space-1) var(--space-3);
  border-radius: var(--radius);
  color: var(--muted);
  font-size: var(--text-sm);
  text-decoration: none;
}
.latest-all:hover {
  background: var(--hover);
  color: var(--fg);
}
@media (max-width: 720px) {
  .home {
    padding-top: 12vh;
  }
}
</style>
