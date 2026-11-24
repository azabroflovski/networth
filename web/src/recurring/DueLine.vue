<script setup lang="ts">
import { computed, ref } from "vue";
import { PhClock } from "@phosphor-icons/vue";
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from "reka-ui";
import type { DuePayment } from "@/lib/api/types";
import { daysBetween, localDate } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { payableNow } from "./due";
import DuePay from "./DuePay.vue";
import { dueTitle } from "./targets";
import UiCallout from "@/ui/UiCallout.vue";

// Payments due, said as a sentence set apart as something to do (UiCallout):
// "Ждут оплаты интернет (уже 5 дней) и коммуналка", one sentence with no
// full stop, as in every callout. Each name opens the paying card (DuePay) by it;
// past three, the rest are counted, a way to the payments. On an account
// page only its payments.
const props = defineProps<{ accountId?: string }>();

const SHOWN = 3;
const due = computed(() =>
  payableNow().filter(
    (d) =>
      !props.accountId ||
      d.recurring.account_id === props.accountId ||
      d.recurring.to_account_id === props.accountId,
  ),
);
const shown = computed(() => due.value.slice(0, SHOWN));
const rest = computed(() => due.value.length - shown.value.length);

// "уже 5 дней": what a late name alone does not say. The amount is not
// said here: the card shows it on a click.
function details(d: DuePayment) {
  const days = daysBetween(d.due_on, localDate());
  if (days <= 0) return "";
  return t("due.late", {
    days: new Intl.NumberFormat(locale.value, {
      style: "unit",
      unit: "day",
      unitDisplay: "long",
    }).format(days),
  });
}
const isLate = (d: DuePayment) => d.due_on < localDate();

// What comes before the i-th name: nothing, a comma, or "и" before the last.
function before(i: number) {
  if (i === 0) return "";
  const last = i === shown.value.length - 1 && rest.value === 0;
  return last ? ` ${t("recurring.and")} ` : ", ";
}

// The name whose card is open.
const open = ref<string | null>(null);
</script>

<template>
  <UiCallout v-if="due.length" :icon="PhClock" class="due-line">
    {{ t("due.waiting") }}
    <template v-for="(d, i) in shown" :key="d.recurring.id"
      >{{ before(i)
      }}<PopoverRoot
        :open="open === d.recurring.id"
        @update:open="(now: boolean) => (open = now ? d.recurring.id : null)"
      >
        <PopoverTrigger class="due-name" :class="{ late: isLate(d) }">{{
          dueTitle(d)
        }}</PopoverTrigger>
        <PopoverPortal>
          <PopoverContent class="due-pop" side="bottom" align="start" :side-offset="6">
            <DuePay :due="d" @done="open = null" />
          </PopoverContent>
        </PopoverPortal> </PopoverRoot
      ><template v-if="details(d)"> ({{ details(d) }})</template></template
    ><template v-if="rest">
      {{ t("recurring.and") }}
      <RouterLink :to="{ name: 'recurring' }" class="due-rest">{{
        t("due.more", { n: rest })
      }}</RouterLink></template
    >
  </UiCallout>
</template>

<style>
/* Unscoped: the card is portalled to body. */
.due-line {
  color: var(--secondary);
}
/* A name is the way to pay it: a thin, pale line under it, darker under
   the pointer; the sentence stays a sentence. */
.due-name {
  padding: 0;
  border: 0;
  background: none;
  color: var(--fg);
  font: inherit;
  font-weight: 500;
  text-decoration: underline 1px var(--rule-strong);
  text-underline-offset: 4px;
  cursor: pointer;
}
.due-name:hover,
.due-name[data-state="open"] {
  text-decoration-color: currentColor;
}
.due-name.late {
  color: var(--danger);
}
.due-rest {
  color: inherit;
}
.due-rest:hover {
  color: var(--fg);
}
</style>
