<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { session } from "@/app/session";
import { failedToLoad } from "@/app/notice";
import type { Total, Transaction } from "@/lib/api/types";
import { localDate } from "@/lib/dates";
import { t } from "@/lib/i18n";
import { sumDecimals } from "@/lib/money";
import { money } from "@/lib/money/show";
import { moneyMap } from "@/map/flows";
import MoneyMap from "@/map/MoneyMap.vue";
import PeriodSwitch from "@/period/PeriodSwitch.vue";
import { usePeriod } from "@/period/period";
import UiEmpty from "@/ui/UiEmpty.vue";
import UiLoading from "@/ui/UiLoading.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import { estimates } from "@/workspace/rates";
import { store } from "@/workspace/store";
import { fetchPage } from "@/workspace/transactionList";

// Where money came from and went in a period, as a map to look around:
// the canvas takes the rest of the window. The flows are weighed in the
// base currency by the rates of the period's last day.
const { period } = usePeriod();
const today = localDate();

const transactions = ref<Transaction[] | null>(null);
const estimated = ref<Total[]>([]);
// Shown once the flows are weighed, so they do not jump.
const weighed = ref(false);

const map = computed(() =>
  moneyMap(transactions.value ?? [], {
    accounts: store.accounts,
    categories: store.categories,
    noCategory: t("transaction.no_category"),
    personName: (id) => store.people.find((p) => p.id === id)?.name ?? "",
  }),
);

async function load() {
  const range = period.value ?? {};
  try {
    const all: Transaction[] = [];
    let cursor: string | undefined;
    do {
      const page = await fetchPage(range, 200, cursor);
      all.push(...page.transactions);
      cursor = page.next_cursor ?? undefined;
    } while (cursor);
    weighed.value = false;
    transactions.value = all;
  } catch (e) {
    failedToLoad(e);
  }
}
watch([period, () => session.workspaceId, () => store.netWorth], load, { immediate: true });

watch(
  () => map.value.flows,
  async (flows) => {
    const on = period.value && period.value.to < today ? period.value.to : today;
    estimated.value = await estimates(
      flows.map((f) => ({ on, amounts: [{ currency: f.currency, amount: f.amount }] })),
    ).catch(() => []);
    weighed.value = true;
  },
);

const rated = (i: number) => {
  const e = estimated.value[i];
  return e && !e.missing.length ? e : null;
};
const weights = computed(() =>
  map.value.flows.map((_, i) => {
    const e = rated(i);
    return e ? Math.abs(Number(e.amount)) : null;
  }),
);

// What a category or a person moved in the period: in its one currency, or
// estimated in the base one when there were several.
const totals = computed(() => {
  const by = new Map<string, number[]>();
  map.value.flows.forEach((f, i) => {
    for (const id of [f.from, f.to]) by.set(id, [...(by.get(id) ?? []), i]);
  });
  const out = new Map<string, string>();
  for (const [id, list] of by) {
    const flows = list.map((i) => map.value.flows[i]!);
    const currency = flows[0]!.currency;
    if (flows.every((f) => f.currency === currency)) {
      out.set(id, money(sumDecimals(flows.map((f) => f.amount)), currency));
      continue;
    }
    const ests = list.map(rated);
    if (ests.every((e) => e))
      out.set(
        id,
        money(sumDecimals(ests.map((e) => e!.amount)), ests[0]!.currency, { approx: true }),
      );
  }
  return out;
});
</script>

<template>
  <div class="page">
    <UiPageHeader>
      {{ t("nav.map") }}
      <template #actions>
        <PeriodSwitch allow-all-time />
      </template>
    </UiPageHeader>

    <UiLoading v-if="!transactions || (map.flows.length && !weighed)" />
    <UiEmpty v-else-if="!map.flows.length" line :title="t('map.empty')" />
    <MoneyMap
      v-else
      class="canvas"
      :nodes="map.nodes"
      :flows="map.flows"
      :weights="weights"
      :totals="totals"
    />
  </div>
</template>

<style scoped>
.page {
  display: flex;
  flex-direction: column;
  height: calc(100vh - var(--space-6) * 2);
  min-height: 480px;
}
.canvas {
  flex: 1;
  min-height: 0;
}
</style>
