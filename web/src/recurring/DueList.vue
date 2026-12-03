<script setup lang="ts">
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from "reka-ui";
import { ref } from "vue";
import type { DuePayment } from "@/lib/api/types";
import { localDate } from "@/lib/dates";
import { t } from "@/lib/i18n";
import { dayText } from "@/lib/i18n/days";
import { mainCurrency } from "@/rates/choice";
import UiLink from "@/ui/UiLink.vue";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import UiMoney from "@/ui/UiMoney.vue";
import DuePay from "./DuePay.vue";
import { dueTitle } from "./targets";

// Payments waiting to be paid, a card of rows: the name and the amount
// after it, since when under it (red once past), "Оплатить" at the end,
// opening the paying card by it.
defineProps<{ due: DuePayment[] }>();
const today = localDate();
const when = (d: DuePayment) =>
  d.due_on === today ? dayText(d.due_on) : t("due.since", { date: dayText(d.due_on) });

// The payment whose paying card is open.
const paying = ref<string | null>(null);
</script>

<template>
  <UiList>
    <UiListItem v-for="d in due" :key="d.recurring.id" :title="dueTitle(d)">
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
</template>

<style scoped>
.late {
  color: var(--danger);
}
.income {
  color: var(--income);
}
</style>
