<script setup lang="ts">
import { PhCaretDown } from "@phosphor-icons/vue";
import { computed } from "vue";
import type { Account } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import PeriodSwitch from "@/period/PeriodSwitch.vue";
import { useShownCurrency } from "@/rates/choice";
import UiChip from "@/ui/UiChip.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import type { ReportState } from "./useReport";

// What the report counts, as chips under its title, as the feed's filters:
// the period, the accounts (all unless some are ticked; their menu stays
// open, the cross takes the choice off), and the currency the sums are in,
// when there is more than one.
const props = defineProps<{ r: ReportState }>();
const { accounts, accountIds, setAccounts } = props.r.scope;
const { shownIn, currencies, setIn } = useShownCurrency();

// Two accounts of one name ("Наличные" in UZS and in USD) say their currency.
const label = (a: Account) =>
  accounts.value.filter((x) => x.name === a.name).length > 1 ? `${a.name} ${a.currency}` : a.name;

const chosen = computed(() => accounts.value.filter((a) => accountIds.value.includes(a.id)));
const accountsText = computed(() => {
  const names = chosen.value.map(label);
  if (!names.length) return t("report.all_accounts");
  return names.length > 2
    ? `${names.slice(0, 2).join(", ")} +${names.length - 2}`
    : names.join(", ");
});

function toggle(id: string) {
  const ids = accountIds.value.includes(id)
    ? accountIds.value.filter((x) => x !== id)
    : [...accountIds.value, id];
  // Every one ticked is all of them.
  setAccounts(ids.length === accounts.value.length ? [] : ids);
}

const accountItems = computed<MenuItem[]>(() => [
  {
    label: t("report.all_accounts"),
    checked: !accountIds.value.length,
    select: () => setAccounts([]),
  },
  "separator",
  ...accounts.value.map((a) => ({
    label: label(a),
    checked: accountIds.value.includes(a.id),
    keep: true,
    select: () => toggle(a.id),
  })),
]);
const currencyItems = computed<MenuItem[]>(() =>
  currencies.value.map((code) => ({
    label: code,
    checked: code === shownIn.value,
    select: () => setIn(code),
  })),
);
</script>

<template>
  <div class="scope">
    <PeriodSwitch allow-all-time />
    <UiChip v-if="accounts.length > 1" :selected="!!chosen.length" @clear="setAccounts([])">
      <UiMenu :items="accountItems" :aria-label="t('report.which_accounts')">
        <template #trigger>
          <button type="button">{{ accountsText }}<PhCaretDown v-if="!chosen.length" /></button>
        </template>
      </UiMenu>
    </UiChip>
    <UiChip v-if="currencies.length > 1">
      <UiMenu :items="currencyItems" :aria-label="t('total.in')">
        <template #trigger>
          <button type="button">{{ shownIn }}<PhCaretDown /></button>
        </template>
      </UiMenu>
    </UiChip>
  </div>
</template>

<style scoped>
.scope {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2);
}
</style>
