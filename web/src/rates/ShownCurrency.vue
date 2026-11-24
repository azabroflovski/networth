<script setup lang="ts">
import { computed } from "vue";
import { t } from "@/lib/i18n";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import { useShownCurrency } from "./choice";

// The code of the currency a page shows its money in, said in its words
// ("… в UZS") and picked there: an action in place, a menu of the currencies.
// With one currency to show, just the code.
const { shownIn, currencies, setIn } = useShownCurrency();
const items = computed<MenuItem[]>(() =>
  currencies.value.map((code) => ({
    label: code,
    checked: code === shownIn.value,
    select: () => setIn(code),
  })),
);
</script>

<template>
  <UiMenu v-if="currencies.length > 1" :items="items" :aria-label="t('total.in')">
    <template #trigger>
      <button type="button" class="code ui-action">{{ shownIn }}</button>
    </template>
  </UiMenu>
  <template v-else>{{ shownIn }}</template>
</template>

<style scoped>
.code {
  padding: 0;
  border: 0;
  background: none;
  font: inherit;
}
</style>
