<script setup lang="ts">
import { computed, nextTick, onMounted, ref } from "vue";
import { exponentOf } from "@/lib/money";
import { personAccount } from "@/workspace/people";
import { post } from "@/workspace/transactions";
import { store } from "@/workspace/store";
import { localDate } from "@/lib/dates";
import { example, t } from "@/lib/i18n";
import { failedToSave } from "@/ui/notice";
import { accountOptions } from "@/transactions/options";
import { debtAction } from "@/transactions/targets";
import { recentAccounts } from "@/accounts/recent";
import { isOpenOwn } from "@/accounts/own";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiDayMenu from "@/ui/UiDayMenu.vue";
import UiTextField from "@/ui/UiTextField.vue";

// The card under a move on a person's page: who and which way are known,
// what is left to say is how much, from or to which account, and when. The
// money is a transfer between my account and the person's.
const props = defineProps<{
  personId: string;
  direction: "to" | "from";
  amount?: string;
  currency?: string;
}>();
const emit = defineEmits<{ done: [] }>();

// An account in the currency asked for, the recently used one first.
function firstAccount() {
  const own = store.accounts.filter(
    (a) => isOpenOwn(a) && (!props.currency || a.currency === props.currency),
  );
  return recentAccounts.value.find((id) => own.some((a) => a.id === id)) ?? own[0]?.id ?? null;
}

const today = localDate();
const amount = ref<string | null>(props.amount ?? null);
const accountId = ref<string | null>(firstAccount());
const description = ref("");
const day = ref(today);
const saving = ref(false);
const card = ref<HTMLElement>();

const accountCurrency = computed(
  () => store.accounts.find((a) => a.id === accountId.value)?.currency,
);
// Lending, paying back, borrowing or being paid back: from the debt now.
const action = computed(() => debtAction(props.personId, props.direction, accountCurrency.value));
const back = computed(() => action.value === "repay" || action.value === "get_back");
const examples = { give: example("debt_give"), back: example("debt_back") };

async function save() {
  if (!amount.value || !accountId.value || !accountCurrency.value || saving.value) return;
  saving.value = true;
  try {
    const theirs = await personAccount(props.personId, accountCurrency.value);
    const [from, to] =
      props.direction === "to" ? [accountId.value, theirs.id] : [theirs.id, accountId.value];
    await post({
      type: "transfer",
      from_account_id: from,
      to_account_id: to,
      amount: amount.value,
      description: description.value.trim() || null,
      occurred_on: day.value,
    });
    emit("done");
  } catch (error) {
    failedToSave(error);
  } finally {
    saving.value = false;
  }
}

onMounted(async () => {
  await nextTick();
  card.value?.querySelector<HTMLInputElement>("input[inputmode=decimal]")?.select();
});
</script>

<template>
  <form ref="card" class="debt-card" @submit.prevent="save">
    <p class="debt-title">{{ t(`entry.${action}`) }}</p>
    <div class="debt-fields">
      <label class="debt-field">
        <span class="debt-label">{{ t("entry.amount") }}</span>
        <UiAmountField
          v-model="amount"
          :exponent="exponentOf(accountCurrency ?? '')"
          :currency="accountCurrency"
          placeholder="0"
        />
      </label>
      <div class="debt-field">
        <span class="debt-label">
          {{ t(direction === "to" ? "entry.from_account" : "entry.to_account") }}
        </span>
        <UiCombobox
          v-model="accountId"
          :options="accountOptions"
          :placeholder="t('entry.account')"
        />
      </div>
    </div>
    <UiTextField
      v-model="description"
      maxlength="500"
      :placeholder="t('person.note', { example: back ? examples.back : examples.give })"
    />
    <div class="debt-foot">
      <UiDayMenu v-model="day" :max="today" class="debt-day" />
      <UiButton type="submit" variant="primary" :disabled="!amount || !accountId || saving">
        {{ t("entry.submit") }}
      </UiButton>
    </div>
  </form>
</template>

<style>
/* Unscoped: the card is portalled to body; .debt-pop is the popover that
   holds it. Looks like the balance card and the due payment's. */
.debt-pop {
  z-index: 30;
}
.debt-card {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
  width: 400px;
  max-width: calc(100vw - 2 * var(--space-4));
  padding: var(--space-4);
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  font-size: var(--text);
  font-weight: 400;
  box-shadow: var(--surface-shadow);
}
.debt-card p {
  margin: 0;
}
.debt-title {
  font-weight: 500;
}
/* Entering a move: captions over the fields, the amount and the account
   side by side, as in the transaction form. */
.debt-fields {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(0, 1.3fr);
  gap: var(--space-3);
}
.debt-field {
  display: grid;
  gap: var(--space-1);
  min-width: 0;
}
.debt-label {
  color: var(--muted);
  font-size: var(--text-sm);
}
.debt-foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
}
.debt-day {
  color: var(--muted);
  font-size: var(--text-sm);
}
</style>
