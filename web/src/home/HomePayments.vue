<script setup lang="ts">
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from "reka-ui";
import { computed, ref } from "vue";
import type { DuePayment } from "@/lib/api/types";
import { localDate } from "@/lib/dates";
import { t } from "@/lib/i18n";
import { dayText } from "@/lib/i18n/days";
import { money } from "@/lib/money/show";
import { mainCurrency } from "@/rates/choice";
import { payableNow } from "@/recurring/due";
import DuePay from "@/recurring/DuePay.vue";
import { soonSpent } from "@/recurring/soon";
import { dueTitle, recurringTitle } from "@/recurring/targets";
import UiMoney from "@/ui/UiMoney.vue";
import UiLink from "@/ui/UiLink.vue";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import UiSection from "@/ui/UiSection.vue";
import { store } from "@/workspace/store";

// The payments, as the home page's other blocks: the list holds what waits
// to be paid, what to do now (the amount after the name, its day in red once
// past, a way to pay it at the row's end); under it, what goes out this week
// said as a sentence naming the payments. None of either: no section.
const SHOWN = 4;
const today = localDate();
const due = computed(() => payableNow());
const week = computed(() => soonSpent(store.due, today));
const rest = computed(() => Math.max(0, due.value.length - SHOWN));

// "На неделе спишется ещё 3 млн UZS и 14,99 USD: Аренда, YouTube Premium":
// the week's expenses by currency ("ещё" when some already wait), then
// their names, three at most.
const NAMED = 3;
const weekSum = computed(() => {
  const { totals } = week.value;
  if (!totals.length) return t("home.week_due");
  const amount = totals.map((m) => money(m.amount, m.currency)).join(` ${t("recurring.and")} `);
  return t(due.value.length ? "home.week_out_more" : "home.week_out", { amount });
});
const weekNames = computed(() => {
  const all = [...new Set(week.value.items.map((d) => recurringTitle(d.recurring)))];
  const named = all.slice(0, NAMED).join(", ");
  return all.length > NAMED
    ? `${named} ${t("recurring.and")} ${t("due.more", { n: all.length - NAMED })}`
    : named;
});

const when = (d: DuePayment) =>
  d.due_on === today ? dayText(d.due_on) : t("due.since", { date: dayText(d.due_on) });

// The payment whose paying card is open.
const paying = ref<string | null>(null);
</script>

<template>
  <UiSection
    v-if="due.length || week.items.length"
    :title="t('nav.recurring')"
    :to="{ name: 'recurring' }"
  >
    <UiList v-if="due.length">
      <UiListItem v-for="d in due.slice(0, SHOWN)" :key="d.recurring.id" :title="dueTitle(d)">
        <template #inline>
          <UiMoney
            v-if="d.recurring.amount"
            format="full"
            :class="{ income: d.recurring.type === 'income' }"
            :value="d.recurring.amount"
            :currency="d.recurring.currency"
            :code="d.recurring.currency !== mainCurrency"
          />
          <template v-else>{{ t("recurring.amount_varies") }}</template>
        </template>
        <template #meta>
          <span :class="{ late: d.due_on < today }">{{ when(d) }}</span>
        </template>
        <template #action>
          <PopoverRoot
            :open="paying === d.recurring.id"
            @update:open="(now: boolean) => (paying = now ? d.recurring.id : null)"
          >
            <PopoverTrigger as-child><UiLink>{{ t("due.pay") }}</UiLink></PopoverTrigger>
            <PopoverPortal>
              <PopoverContent class="due-pop" side="bottom" align="end" :side-offset="6">
                <DuePay :due="d" @done="paying = null" />
              </PopoverContent>
            </PopoverPortal>
          </PopoverRoot>
        </template>
      </UiListItem>
    </UiList>
    <RouterLink v-if="rest" :to="{ name: 'recurring' }" class="more">
      {{ t("due.more", { n: rest }) }}
    </RouterLink>
    <template v-if="week.items.length" #note>
      {{ weekSum }}
      <RouterLink :to="{ name: 'recurring' }" class="week-names">{{ weekNames }}</RouterLink>
    </template>
  </UiSection>
</template>

<style scoped>
.late {
  color: var(--danger);
}
.income {
  color: var(--income);
}
.more {
  display: inline-block;
  margin-top: var(--space-2);
  color: var(--muted);
  font-size: var(--text);
  text-decoration: none;
}
.more:hover {
  color: var(--fg);
}
.week-names {
  color: inherit;
}
.week-names:hover {
  color: var(--fg);
}
</style>
