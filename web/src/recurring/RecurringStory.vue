<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import type { RecurringCosts } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import { exponentOf } from "@/lib/money";
import { mostAccountsFirst } from "@/rates/choice";
import Estimate from "@/rates/Estimate.vue";
import UiLead from "@/ui/UiLead.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import UiMoney from "@/ui/UiMoney.vue";
import { recurringCosts } from "@/workspace/recurring";
import { store } from "@/workspace/store";
import { shareOfIncome } from "./costs";

// What the list adds up to, in one sentence: spent and received each month or
// each year (its first words are a menu, "Каждый месяц", kept in the
// address: ?per=year),
// all of it estimated in the base currency when there is a rate for every
// currency (a click tells how), else each currency's, the one with most
// accounts first; the amounts stand out. Then what they mean: the share of
// regular income spent, on a line of its own, quieter. A payment with no
// fixed amount is said in its row.
const PERS = ["month", "year"] as const;
type Per = (typeof PERS)[number];
const route = useRoute();
const router = useRouter();
const per = computed<Per>({
  get: () => PERS.find((p) => p === route.query.per) ?? "month",
  set: (p) => router.replace({ query: { ...route.query, per: p === "month" ? undefined : p } }),
});
const perMenu = computed<MenuItem[]>(() =>
  PERS.map((p) => ({
    label: t(`recurring.per.${p}`),
    checked: p === per.value,
    select: () => (per.value = p),
  })),
);
const amountFor = (c: { month: string; year: string }) => c[per.value];

// Counted by the server, again whenever the templates change.
const costs = ref<RecurringCosts | null>(null);
watch(
  () => store.recurring,
  async () => {
    costs.value = await recurringCosts().catch(() => null);
  },
  { immediate: true },
);
const sideOf = (type: "expense" | "income") => {
  const side = costs.value?.[type];
  if (!side) return null;
  const currencies = mostAccountsFirst(side.currencies, (c) => c.currency);
  if (!currencies.length) return null;
  const total = side.total[per.value];
  const estimated = currencies.length > 1 && !total.missing.length ? total : null;
  const [first, ...rest] = currencies;
  return {
    estimated,
    // The one amount shown large, when not estimated.
    main: estimated ? null : { amount: amountFor(first!), currency: first!.currency },
    rest: estimated ? [] : rest,
  };
};
const paid = computed(() => sideOf("expense"));
const got = computed(() => sideOf("income"));
const amountOf = (side: ReturnType<typeof sideOf>) =>
  side?.estimated
    ? { amount: side.estimated.amount, currency: side.estimated.currency }
    : (side?.main ?? null);
// Spent, then received: the sides with anything in them.
const sides = computed(() =>
  (
    [
      ["spend", paid.value],
      ["get", got.value],
    ] as const
  ).flatMap(([key, side]) =>
    side
      ? [
          {
            key,
            estimated: side.estimated,
            amounts: side.main
              ? [
                  side.main,
                  ...side.rest.map((c) => ({ amount: amountFor(c), currency: c.currency })),
                ]
              : [],
          },
        ]
      : [],
  ),
);
const share = computed(() => {
  const p = amountOf(paid.value);
  return p ? shareOfIncome(p, amountOf(got.value), exponentOf(p.currency)) : null;
});
</script>

<template>
  <!-- What it adds up to, in a sentence whose first words are the period's
       menu; the amounts stand out in it. Then what they mean. -->
  <UiLead v-if="sides.length" class="story">
    <UiMenu :items="perMenu" :aria-label="t('recurring.per_label')">
      <template #trigger>
        <button type="button" class="per">{{ t(`recurring.per.${per}`) }}</button>
      </template>
    </UiMenu>
    <template v-for="(side, i) in sides" :key="side.key">
      {{ ` ${t(i ? "recurring.and_get" : `recurring.${side.key}`)} ` }}
      <span class="amounts">
        <Estimate v-if="side.estimated" :total="side.estimated" />
        <template v-for="(m, j) in side.amounts" :key="m.currency">
          {{ j ? ", " : "" }}<UiMoney :value="m.amount" :currency="m.currency" />
        </template> </span
      ><template v-if="i === sides.length - 1">.</template>
    </template>
  </UiLead>
  <p v-if="sides.length && share !== null" class="share">
    {{ t("recurring.share", { percent: share }) }}.
  </p>
</template>

<style scoped>
/* The page's opening: what the list adds up to, and under it, quieter, what
   that means. */
.story {
  max-width: 760px;
  margin-bottom: var(--space-1);
}
.story:not(:has(+ .share)) {
  margin-bottom: var(--space-5);
}
.share {
  margin: 0 0 var(--space-5);
  color: var(--muted);
  font-size: var(--text-sm);
}
/* The period, as the first words: "Каждый месяц", the sentence's own text,
   no caret; a dotted underline says it can be clicked, as on an estimate. */
.per {
  padding: 0;
  text-decoration: underline dotted var(--rule-strong);
  text-underline-offset: 4px;
}
.per:hover {
  text-decoration-color: currentColor;
}
.amounts {
  color: var(--fg);
  font-weight: 600;
}
</style>
