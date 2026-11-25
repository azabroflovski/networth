<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { session } from "@/app/session";
import type { Total } from "@/lib/api/types";
import { formatMonthOf, localDate, monthRange, shiftMonth } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { isZero, negate, sumDecimals } from "@/lib/money";
import { money } from "@/lib/money/show";
import Estimate from "@/rates/Estimate.vue";
import { failedToLoad } from "@/app/notice";
import UiMoney from "@/ui/UiMoney.vue";
import { incomeExpense, netWorthOn, netWorthTotalIn } from "@/workspace/reports";
import { store } from "@/workspace/store";
import { worthByCurrency as worth } from "./networth";

// On top, quietly, "your net worth" over the figure, very large (the ≈ of
// an estimate quieter than it): one estimated figure with several
// currencies (a click tells what it is made of), else the currency with
// most accounts, the others in a line under it; then, said as a sentence,
// how it moved this month and what the month took, a way to the report.
const baseCurrency = computed(
  () => session.workspaces.find((w) => w.id === session.workspaceId)?.base_currency ?? "USD",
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

// What this month took so far and the net worth when it began, in the
// currency of the figure; again after anything is written.
const spent = ref<{ currency: string; amount: string }[]>([]);
const before = ref<{ currency: string; net: string }[] | null>(null);
async function load() {
  const month = localDate().slice(0, 7);
  const { from } = monthRange(month);
  try {
    const into = monthIn.value;
    const [report, start] = await Promise.all([
      incomeExpense(from, localDate(), undefined, into),
      netWorthOn(monthRange(shiftMonth(month, -1)).to, undefined, into),
    ]);
    spent.value = report.currencies.map((c) => ({ currency: c.currency, amount: c.expense.total }));
    before.value = start.currencies;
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
  const up = !moved.startsWith("-");
  return {
    name: formatMonthOf(localDate().slice(0, 7), locale.value),
    change: isZero(moved) ? "" : money(moved, currency, { sign: "always", code: false }),
    up,
    spent: spentText,
  };
});

// The sentence around the change, so the figure in it can be coloured:
// what comes before it and after it.
const around = computed(() => {
  const m = month.value;
  if (!m?.change) return null;
  const [lead = "", tail = ""] = t("home.month_change", {
    month: m.name,
    money: "\u0001",
  }).split("\u0001");
  return { lead, tail };
});
</script>

<template>
  <header class="hello">
    <h1 class="hello-title">{{ t("home.networth_title") }}</h1>
    <p v-if="estimated && total" class="hello-worth">
      <Estimate :total="total" :options="totalCurrencies" :on="localDate()" @in="showIn" />
    </p>
    <template v-else-if="worth[0]">
      <RouterLink
        v-tip="t('networth.subtitle')"
        :to="{ name: 'report' }"
        class="hello-worth ui-hover-fill"
      >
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
      <template v-if="around"
        >{{ around.lead }}<span :class="month.up ? 'up' : 'down'">{{ month.change }}</span
        >{{ around.tail
        }}<template v-if="month.spent">{{
          t("home.month_spent", { money: month.spent })
        }}</template></template
      >
      <template v-else>{{ t("home.spent", { month: month.name, money: month.spent }) }}</template>
    </RouterLink>
  </header>
</template>

<style scoped>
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
/* The one figure the page is about: a step above the page's figures. */
.hello-worth {
  margin-block: 0;
  color: var(--fg);
  font-size: calc(var(--text-figure) * 1.25);
  font-weight: 600;
  letter-spacing: var(--tracking-tight);
  line-height: 1.15;
}
/* "≈" only says it is an estimate: quieter and smaller than the figure. */
.hello-worth :deep(.approx) {
  color: var(--muted);
  font-size: 0.6em;
  font-weight: 400;
  vertical-align: 0.15em;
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
/* What the month did, said as a sentence at the size of the page's text. */
.hello-month {
  max-width: 32em;
  padding: 2px var(--space-2);
  border-radius: var(--radius);
  color: var(--secondary);
  font-size: var(--text);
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
</style>
