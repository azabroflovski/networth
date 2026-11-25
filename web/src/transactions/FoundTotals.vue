<script setup lang="ts">
import { ref, watch } from "vue";
import Estimate from "@/rates/Estimate.vue";
import type { TransactionTotals } from "@/lib/api/types";
import { store } from "@/workspace/store";
import { transactionTotals } from "@/workspace/transactions";
import type { Range } from "@/workspace/transactionList";
import { count, t } from "@/lib/i18n";
import { isZero } from "@/lib/money";
import { failedToLoad } from "@/app/notice";
import UiMoney from "@/ui/UiMoney.vue";
import UiNote from "@/ui/UiNote.vue";

// What a filter or a search found, said above the list: how many, what they
// spent and what came in. Summed by the server over everything found, the
// pages not loaded yet too, the same way as the report; the list is not
// waited for. In several currencies with a rate for each, a sum is one
// estimate in the base currency, each day by its rate (apart a click away).
// `plain`: said of a month in the feed, not of what was searched.
const props = defineProps<{ query: Range; plain?: boolean }>();

const totals = ref<TransactionTotals | null>(null);
let latest = 0;
watch(
  // Again after anything in the list changes: an edit moves the sums.
  [() => JSON.stringify(props.query), () => store.transactions],
  async () => {
    const load = ++latest;
    const found = await transactionTotals(props.query).catch((e) => (failedToLoad(e), null));
    if (load === latest) totals.value = found;
  },
  { immediate: true },
);

const spent = () => totals.value?.currencies.filter((c) => !isZero(c.spent)) ?? [];
const received = () => totals.value?.currencies.filter((c) => !isZero(c.received)) ?? [];
// What was spent (or came in) in several currencies, estimated in one.
const estimated = (key: "spent" | "received") => {
  const total = totals.value?.total[key];
  return total && total.parts.length > 1 && !total.missing.length ? total : null;
};
</script>

<template>
  <UiNote v-if="totals?.count" class="found" :class="{ plain }">
    {{
      plain
        ? count("count.ops", totals.count)
        : t("found.count", { ops: count("count.ops", totals.count) })
    }}<template v-if="spent().length">
      · {{ t("found.spent") }}
      <Estimate
        v-if="estimated('spent')"
        :total="estimated('spent')!"
        :note="t('estimate.by_day')"
      />
      <template v-for="(c, i) in estimated('spent') ? [] : spent()" :key="c.currency">
        <template v-if="i">{{ ` ${t("recurring.and")} ` }}</template>
        <UiMoney :value="c.spent" :currency="c.currency" />
      </template> </template
    ><template v-if="received().length">
      · {{ t("found.received") }}
      <Estimate
        v-if="estimated('received')"
        :total="estimated('received')!"
        :note="t('estimate.by_day')"
      />
      <template v-for="(c, i) in estimated('received') ? [] : received()" :key="c.currency">
        <template v-if="i">{{ ` ${t("recurring.and")} ` }}</template>
        <UiMoney :value="c.received" :currency="c.currency" />
      </template>
    </template>
  </UiNote>
</template>

<style scoped>
/* At the size of the page's text, quieter: what was found. */
.found {
  color: var(--secondary);
  font-size: var(--text);
}
/* A month's line in the feed: what the month came to, at the text's size,
   well under its name. */
.plain {
  color: var(--secondary);
  font-size: var(--text);
}
.found {
  margin-bottom: var(--space-3);
}
</style>
