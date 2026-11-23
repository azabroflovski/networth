<script setup lang="ts">
import { computed } from "vue";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import { isOpenOwn } from "@/accounts/own";
import { ALL } from "./choice";

// Which money a page counts, as a quiet menu in its header; none with one
// currency. With `all` (the base currency and those it has no rate for),
// first all of it in the base currency ("All in UZS"), then a part of it by
// the accounts' currency ("Accounts in USD").
const props = defineProps<{
  currencies: string[];
  all?: { base: string; missing: string[] };
}>();
const model = defineModel<string>({ required: true });

// Own accounts and loans, not people: a debt with a person has its own page.
const count = (code: string) =>
  store.accounts.filter((a) => a.currency === code && isOpenOwn(a)).length;
const allItem = computed<MenuItem[]>(() => {
  const all = props.all;
  if (!all) return [];
  const label = t("currency.all_in", { code: all.base });
  return [
    {
      label: all.missing.length
        ? `${label} · ${t("currency.without", { codes: all.missing.join(", ") })}`
        : label,
      checked: model.value === ALL,
      select: () => (model.value = ALL),
    },
  ];
});
const items = computed<MenuItem[]>(() => [
  ...allItem.value,
  ...props.currencies.map((code) => ({
    label: count(code)
      ? `${t("currency.accounts_in", { code })} · ${count(code)}`
      : t("currency.accounts_in", { code }),
    checked: code === model.value,
    select: () => (model.value = code),
  })),
]);
const label = computed(() =>
  model.value === ALL && props.all
    ? t("currency.all_in", { code: props.all.base })
    : t("currency.accounts_in", { code: model.value }),
);
</script>

<template>
  <UiMenu
    v-if="currencies.length > 1"
    :items="items"
    align="end"
    trigger="control"
    caret
    class="currency-menu"
  >
    {{ label }}
  </UiMenu>
</template>
