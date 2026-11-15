<script setup lang="ts">
import { ref, watch } from "vue";
import type { TransactionTotals } from "@/api/types";
import { exponentOf, store, transactionTotals, type Range } from "@/data";
import { t } from "@/i18n";
import { isZero } from "@/money";
import { failedToLoad } from "@/notice";
import UiMoney from "@/ui/UiMoney.vue";
import UiNote from "@/ui/UiNote.vue";

// What a filter or a search found, said above the list: how many, what they
// spent and what came in. Summed by the server over everything found, the
// pages not loaded yet too, the same way as the report; the list is not
// waited for.
const props = defineProps<{ query: Range }>();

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
</script>

<template>
  <UiNote v-if="totals" class="found">
    {{ t("found.count", { n: totals.count })
    }}<template v-if="spent().length">
      · {{ t("found.spent") }}
      <template v-for="(c, i) in spent()" :key="c.currency">
        <template v-if="i">{{ ` ${t("recurring.and")} ` }}</template>
        <UiMoney :value="c.spent" :currency="c.currency" :exponent="exponentOf(c.currency)" />
      </template> </template
    ><template v-if="received().length">
      · {{ t("found.received") }}
      <template v-for="(c, i) in received()" :key="c.currency">
        <template v-if="i">{{ ` ${t("recurring.and")} ` }}</template>
        <UiMoney :value="c.received" :currency="c.currency" :exponent="exponentOf(c.currency)" />
      </template>
    </template>
  </UiNote>
</template>

<style scoped>
.found {
  margin-bottom: var(--space-3);
}
</style>
