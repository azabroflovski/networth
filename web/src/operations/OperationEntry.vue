<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { t } from "@/i18n";
import { exponentOf, post, store } from "@/sample";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiTextField from "@/ui/UiTextField.vue";
import { accountOptions, categoryOptions } from "./options";

const props = defineProps<{ accountId?: string }>();

type EntryType = "expense" | "income" | "transfer";
const types: EntryType[] = ["expense", "income", "transfer"];

const type = ref<EntryType>("expense");
const description = ref("");
const category = ref<string | null>(null);
const account = ref<string | null>(props.accountId ?? store.accounts[0]?.id ?? null);
const toAccount = ref<string | null>(null);
const amount = ref<string | null>(null);
const submitted = ref(false);
const root = ref<HTMLFormElement>();

const currency = computed(() => store.accounts.find((a) => a.id === account.value)?.currency);
const toOptions = computed(() => accountOptions.value.filter((o) => o.value !== account.value));

watch(type, () => (category.value = null));
watch(
  () => props.accountId,
  (id) => id && (account.value = id),
);

function focus() {
  root.value?.querySelector("input")?.focus();
}
defineExpose({ focus });

function submit() {
  submitted.value = true;
  if (!amount.value || !account.value) return;
  if (type.value === "transfer") {
    if (!toAccount.value) return;
    post({
      type: "transfer",
      from_account_id: account.value,
      to_account_id: toAccount.value,
      amount: amount.value,
      description: description.value.trim() || null,
    });
  } else {
    post({
      type: type.value,
      account_id: account.value,
      lines: [{ amount: amount.value, category_id: category.value }],
      description: description.value.trim() || null,
    });
  }
  description.value = "";
  category.value = null;
  amount.value = null;
  submitted.value = false;
  focus();
}
</script>

<template>
  <form ref="root" class="entry" autocomplete="off" @submit.prevent="submit">
    <div class="types" role="group">
      <button
        v-for="k in types"
        :key="k"
        type="button"
        :aria-pressed="type === k"
        @click="type = k"
      >
        {{ t(`type.${k}`) }}
      </button>
    </div>
    <div class="fields">
      <UiTextField v-model="description" :placeholder="t('entry.description')" />
      <template v-if="type === 'transfer'">
        <UiCombobox
          v-model="account"
          :options="accountOptions"
          :placeholder="t('entry.from')"
          :invalid="submitted && !account"
        />
        <UiCombobox
          v-model="toAccount"
          :options="toOptions"
          :placeholder="t('entry.to')"
          :invalid="submitted && !toAccount"
        />
      </template>
      <template v-else>
        <UiCombobox
          v-model="category"
          :options="categoryOptions(type)"
          :placeholder="t('entry.category')"
        />
        <UiCombobox
          v-model="account"
          :options="accountOptions"
          :placeholder="t('entry.account')"
          :invalid="submitted && !account"
        />
      </template>
      <UiAmountField
        v-model="amount"
        :exponent="currency ? exponentOf(currency) : 2"
        :currency="currency"
        :invalid="submitted && !amount"
        placeholder="0"
      />
      <UiButton type="submit" variant="primary">{{ t("entry.submit") }}</UiButton>
    </div>
  </form>
</template>

<style scoped>
.entry {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}
.types {
  display: flex;
  gap: var(--space-4);
}
.types button {
  height: 24px;
  padding: 0;
  border: 0;
  background: none;
  color: var(--muted);
  cursor: pointer;
}
.types button:hover,
.types button[aria-pressed="true"] {
  color: var(--fg);
}
.types button[aria-pressed="true"] {
  font-weight: 500;
}
.fields {
  display: grid;
  grid-template-columns: minmax(0, 1.5fr) minmax(0, 1fr) minmax(0, 1fr) 150px auto;
  gap: var(--space-2);
}
</style>
