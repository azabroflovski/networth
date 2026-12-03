<script setup lang="ts">
import { computed } from "vue";
import { monthRange } from "@/lib/dates";
import { count, t } from "@/lib/i18n";
import Estimate from "@/rates/Estimate.vue";
import UiMoney from "@/ui/UiMoney.vue";
import type { Range } from "@/workspace/transactionList";
import { useTotals } from "./totals";

// What a month of the feed came to, in its card: what was spent and what
// came in, each on its line with the figure on the right; under them, quietly,
// how many operations, and the month's report when nothing is filtered (the
// report's figures are the month's whole).
const props = defineProps<{ month: string; filters: Range }>();
const range = computed(() => monthRange(props.month));
const { totals, sums, sides, estimated } = useTotals(() => ({ ...props.filters, ...range.value }));
const whole = computed(() => !Object.values(props.filters).some(Boolean));
</script>

<template>
  <div class="month-totals">
    <p v-if="!totals" class="quiet">…</p>
    <template v-else>
      <dl v-if="sides.length">
        <div v-for="side in sides" :key="side" class="line">
          <dt>{{ t(`month.${side}`) }}</dt>
          <dd :class="side">
            <Estimate
              v-if="estimated(side)"
              :total="estimated(side)!"
              :note="t('estimate.by_day')"
            />
            <span v-for="c in estimated(side) ? [] : sums(side)" v-else :key="c.currency">
              <UiMoney :value="c[side]" :currency="c.currency" />
            </span>
          </dd>
        </div>
      </dl>
      <p class="foot">
        <span class="quiet">{{ count("count.ops", totals.count) }}</span>
        <RouterLink v-if="whole" :to="{ name: 'report', query: range }" class="report">
          {{ t("month.report") }} →
        </RouterLink>
      </p>
    </template>
  </div>
</template>

<style scoped>
.month-totals {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
  min-width: 240px;
}
dl,
p {
  margin: 0;
}
dl {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
}
.line {
  display: flex;
  justify-content: space-between;
  gap: var(--space-4);
  font-size: var(--text);
}
dt {
  color: var(--secondary);
}
dd {
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  margin: 0;
  font-weight: 500;
}
.received {
  color: var(--income);
}
.foot {
  display: flex;
  justify-content: space-between;
  gap: var(--space-4);
  font-size: var(--text-meta);
}
.quiet {
  color: var(--muted);
}
.report {
  color: var(--secondary);
  text-decoration: none;
}
.report:hover {
  color: var(--fg);
}
</style>
