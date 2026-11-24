<script setup lang="ts">
import { computed } from "vue";
import type { Account } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import ShownCurrency from "@/rates/ShownCurrency.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import type { ReportState } from "./useReport";

// What the report counts, said in words under its title, each part a choice
// as "Каждый месяц" on the recurring page: "Собран по всем вашим счетам,
// суммы в UZS", "Собран по счетам «Карта» и «Вклад», суммы в USD по курсу". The accounts are ticked in their menu, which stays open; the
// currency is one of the workspace's (ShownCurrency).
const props = defineProps<{ r: ReportState }>();
const { accounts, accountIds, setAccounts } = props.r.scope;

// Two accounts of one name ("Наличные" in UZS and in USD) say their currency.
const label = (a: Account) =>
  accounts.value.filter((x) => x.name === a.name).length > 1 ? `${a.name} ${a.currency}` : a.name;

const chosenAccounts = computed(() =>
  accounts.value.filter((a) => accountIds.value.includes(a.id)),
);
const accountsText = computed(() => {
  const names = chosenAccounts.value.map(label);
  if (!names.length) return t("report.all_your_accounts");
  if (names.length === 1) return t("report.one_account", { name: names[0]! });
  if (names.length === 2) return t("report.accounts_two", { a: names[0]!, b: names[1]! });
  return t("report.accounts_more", { a: names[0]!, b: names[1]!, n: names.length - 2 });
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
const many = computed(() => accounts.value.length > 1);
</script>

<template>
  <!-- "Собран по всем вашим счетам, суммы в UZS"; "по курсу" when some of
       it was estimated. The names stand in quotes after "счёту"/"счетам",
       as written: nothing declines them. -->
  <p class="scope">
    {{ t("report.here") }}
    <UiMenu v-if="many" :items="accountItems" :aria-label="t('report.which_accounts')">
      <template #trigger>
        <button type="button" class="part ui-action">{{ accountsText }}</button>
      </template>
    </UiMenu>
    <template v-else>{{ accountsText }}</template>{{ `, ${t("report.sums_in")} `
    }}<ShownCurrency />{{ r.estimated.value ? ` ${t("report.by_rate")}` : "" }}
  </p>
</template>

<style scoped>
.scope {
  margin: 0;
}
.part {
  padding: 0;
  border: 0;
  background: none;
  font: inherit;
}
</style>
