<script setup lang="ts">
import Estimate from "@/rates/Estimate.vue";
import type { Range } from "@/workspace/transactionList";
import { count, t } from "@/lib/i18n";
import UiMoney from "@/ui/UiMoney.vue";
import UiNote from "@/ui/UiNote.vue";
import { useTotals } from "./totals";

// What a filter or a search found, said above the list: how many, what they
// spent and what came in; the list is not waited for. A sum in several
// currencies is one estimate, each day by its rate (apart a click away).
const props = defineProps<{ query: Range }>();
const { totals, sums, sides, estimated } = useTotals(() => props.query);
</script>

<template>
  <UiNote v-if="totals?.count" class="found">
    {{ t("found.count", { ops: count("count.ops", totals.count) }) }}
    <template v-for="side in sides" :key="side">
      · {{ t(`found.${side}`) }}
      <Estimate v-if="estimated(side)" :total="estimated(side)!" :note="t('estimate.by_day')" />
      <template v-else>
        <template v-for="(c, n) in sums(side)" :key="c.currency">
          <template v-if="n">{{ ` ${t("recurring.and")} ` }}</template>
          <UiMoney :value="c[side]" :currency="c.currency" />
        </template>
      </template>
    </template>
  </UiNote>
</template>

<style scoped>
/* At the size of the page's text, quieter: what was found. */
.found {
  margin-bottom: var(--space-3);
  color: var(--secondary);
  font-size: var(--text);
}
</style>
