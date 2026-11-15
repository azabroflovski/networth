<script setup lang="ts">
import { PhCaretDown } from "@phosphor-icons/vue";
import { computed } from "vue";
import { store } from "@/data";
import { t } from "@/i18n";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import { isOpenOwn } from "@/accounts";

// Which accounts a page counts, by their currency, as a quiet menu in its
// header; none with one. It picks a part of the money, not a currency to
// convert to (there are no rates), and says so: "Accounts in USD".
const props = defineProps<{ currencies: string[] }>();
const model = defineModel<string>({ required: true });

// Own accounts and loans, not people: a debt with a person has its own page.
const count = (code: string) =>
  store.accounts.filter((a) => a.currency === code && isOpenOwn(a)).length;
const items = computed<MenuItem[]>(() =>
  props.currencies.map((code) => ({
    label: count(code)
      ? `${t("currency.accounts_in", { code })} · ${count(code)}`
      : t("currency.accounts_in", { code }),
    checked: code === model.value,
    select: () => (model.value = code),
  })),
);
</script>

<template>
  <UiMenu v-if="currencies.length > 1" :items="items" align="end" class="currency-menu">
    {{ t("currency.accounts_in", { code: model }) }} <PhCaretDown class="caret" />
  </UiMenu>
</template>

<style scoped>
.currency-menu {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  height: var(--control-h);
  padding: 0 var(--space-2);
  border-radius: var(--radius);
  color: var(--muted);
}
.currency-menu:hover,
.currency-menu[data-state="open"] {
  background: var(--hover);
  color: var(--fg);
}
.caret {
  font-size: 12px;
}
</style>
