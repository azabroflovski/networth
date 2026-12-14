<script setup lang="ts">
import { exponentOf } from "@/lib/money";
import type { Option } from "./UiCombobox.vue";
import UiAmountField from "./UiAmountField.vue";
import UiInlineCombobox from "./UiInlineCombobox.vue";

// The amount a form is about, large, its currency's code right after it,
// chosen by a click (an account's balance, a debt).
defineProps<{ currencies: Option[]; invalid?: boolean; placeholder?: string }>();
const amount = defineModel<string | null>({ default: null });
const currency = defineModel<string>("currency", { required: true });
defineOptions({ inheritAttrs: false });
</script>

<template>
  <span class="ui-figure-field">
    <UiAmountField
      v-model="amount"
      v-bind="$attrs"
      figure
      :exponent="exponentOf(currency)"
      :invalid="invalid"
      :placeholder="placeholder"
    />
    <UiInlineCombobox
      class="currency"
      :value="currency"
      :options="currencies"
      searchable
      @save="(code) => (currency = code)"
    />
  </span>
</template>

<style scoped>
.ui-figure-field {
  display: flex;
  align-items: baseline;
  gap: var(--space-2);
}
.currency {
  flex: none;
  color: var(--muted);
  font-size: var(--text-lg);
}
</style>
