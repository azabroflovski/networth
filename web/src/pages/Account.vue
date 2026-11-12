<script setup lang="ts">
import { computed } from "vue";
import { useRoute } from "vue-router";
import MonthSwitch from "@/MonthSwitch.vue";
import { t } from "@/i18n";
import { negate } from "@/money";
import { useMonth } from "@/month";
import OperationEntry from "@/operations/OperationEntry.vue";
import OperationList from "@/operations/OperationList.vue";
import { LIABILITY_TYPES } from "@/operations/rows";
import { exponentOf, store } from "@/sample";
import UiMoney from "@/ui/UiMoney.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";

const route = useRoute();
const { month } = useMonth();

const account = computed(() => store.accounts.find((a) => a.id === route.params.id));
const balance = computed(() =>
  account.value && LIABILITY_TYPES.has(account.value.type)
    ? negate(account.value.balance)
    : account.value?.balance,
);
const transactions = computed(() =>
  store.transactions.filter(
    (tx) =>
      tx.occurred_on.startsWith(month.value) &&
      tx.entries.some((e) => e.account_id === account.value?.id),
  ),
);
</script>

<template>
  <template v-if="account && balance !== undefined">
    <UiPageHeader>
      {{ account.name }}
      <template #subtitle>
        {{ t(`account_type.${account.type}`) }} ·
        <UiMoney
          :value="balance"
          :currency="account.currency"
          :exponent="exponentOf(account.currency)"
        />
      </template>
      <template #actions><MonthSwitch /></template>
    </UiPageHeader>
    <OperationEntry :account-id="account.id" />
    <OperationList :transactions="transactions" :account-id="account.id" />
  </template>
  <p v-else class="missing">{{ t("account.not_found") }}</p>
</template>

<style scoped>
.missing {
  color: var(--muted);
}
</style>
