<script setup lang="ts">
import { formatDay } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { negate } from "@/lib/money";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiSection from "@/ui/UiSection.vue";
import { plain, stateOf } from "./debt";
import type { Step } from "./history";

// How the debt came about, newest first, a list on a card: each step what
// happened (its words say which way), under it the day, the account and what
// the user wrote; on the right how much, signed as my money moved (given
// out, got in). What is owed now is the page's figure, not repeated; only a
// step that settled it says so, under its amount. Each opens its operation.
defineProps<{ timeline: Step[] }>();

// Money given to the person, or got from them, whatever the words.
const given = new Set(["lend", "repay"]);
const got = new Set(["borrow", "get_back"]);

// The day, the account and what the user wrote.
const details = (step: Step) =>
  [formatDay(step.tx.occurred_on, locale.value), step.mine, step.tx.description]
    .filter(Boolean)
    .join(" · ");

// On this page every step is about the debt, so its name says only who
// moved the money.
const stepName = (kind: string) =>
  kind in shortSteps ? t(shortSteps[kind]!) : t(`person.step.${kind}` as Parameters<typeof t>[0]);
const shortSteps: Record<string, Parameters<typeof t>[0]> = {
  lend: "person.short.lend",
  repay: "person.short.repay",
  borrow: "person.short.borrow",
  get_back: "person.short.get_back",
};
</script>

<template>
  <UiSection v-if="timeline.length" :title="t('transaction.history')">
    <UiList>
      <UiListItem
        v-for="step in timeline"
        :key="`${step.tx.id}-${step.currency}`"
        :to="{ name: 'transactions', query: { op: step.tx.id } }"
        :title="stepName(step.kind)"
        :meta="details(step)"
      >
        <UiMoney
          format="full"
          :value="given.has(step.kind) ? negate(plain(step.amount)) : plain(step.amount)"
          :currency="step.currency"
          sign="always"
          :class="{ in: got.has(step.kind) }"
        />
        <template v-if="stateOf(step.after) === 'settled'" #aside>{{
          t("person.after.settled")
        }}</template>
      </UiListItem>
    </UiList>
  </UiSection>
</template>

<style scoped>
/* Money that came back in, as income elsewhere. */
.in {
  color: var(--income);
}
</style>
