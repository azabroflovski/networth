<script setup lang="ts">
import {
  PhBank,
  PhCardholder,
  PhCreditCard,
  PhMoney,
  PhPiggyBank,
  PhReceipt,
  PhVault,
} from "@phosphor-icons/vue";
import { type Component, computed, onMounted, ref } from "vue";
import type { Account } from "@/api/types";
import { createAccount, exponentOf, store } from "@/data";
import { localCurrency } from "@/money";
import { t } from "@/i18n";
import { showError } from "@/notice";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiBadge from "@/ui/UiBadge.vue";
import UiButton from "@/ui/UiButton.vue";
import UiSelect from "@/ui/UiSelect.vue";
import UiTextField from "@/ui/UiTextField.vue";

// A new account's fields, in the dialog or on the welcome screen. `cancel`
// names the way out (cancel, skip); without it there is none.
defineProps<{ cancel?: string }>();
const emit = defineEmits<{ created: [account: Account]; cancel: [] }>();

type Kind = Exclude<Account["type"], "person">;

// One choice among all types, picked by sight: money I have first, then
// money I owe, marked as debt. The balance is asked in the words of the side.
type Side = "money" | "debt";
const groups: { key: Side; types: { type: Kind; icon: Component }[] }[] = [
  {
    key: "money",
    types: [
      { type: "card", icon: PhCreditCard },
      { type: "cash", icon: PhMoney },
      { type: "bank", icon: PhBank },
      { type: "deposit", icon: PhVault },
      { type: "savings", icon: PhPiggyBank },
    ],
  },
  {
    key: "debt",
    types: [
      { type: "credit_card", icon: PhCardholder },
      { type: "loan", icon: PhReceipt },
    ],
  },
];

const currencyOptions = computed(() =>
  store.currencies.map((c) => ({ value: c.code, label: c.code, hint: c.name })),
);

const name = ref("");
const type = ref<Kind>("card");
const currency = ref("");
const opening = ref<string | null>(null);
const tried = ref(false);
const nameField = ref<HTMLElement>();

const owed = computed(() =>
  groups.find((g) => g.key === "debt")!.types.some((k) => k.type === type.value),
);
const balanceCaption = computed(() =>
  owed.value
    ? t(`account.balance.${type.value as "credit_card" | "loan"}`)
    : t("account.opening_balance"),
);

const known = (code: string | null | undefined) =>
  store.currencies.find((c) => c.code === code)?.code;

// The currency of the accounts there are, else of where the person is.
const usedCurrency = computed(() => {
  const own = store.accounts.find((a) => a.type !== "person")?.currency;
  const local = localCurrency(Intl.DateTimeFormat().resolvedOptions().timeZone);
  return known(own) ?? known(local) ?? known("USD") ?? store.currencies[0]?.code ?? "";
});
currency.value = usedCurrency.value;

function focusName() {
  nameField.value?.querySelector("input")?.focus();
}
onMounted(focusName);

function pick(kind: Kind) {
  type.value = kind;
  focusName();
}

async function submit() {
  tried.value = true;
  if (!name.value.trim() || !currency.value) return;
  try {
    const account = await createAccount({
      name: name.value.trim(),
      type: type.value,
      currency: currency.value,
      opening_balance: opening.value ?? "0",
    });
    emit("created", account);
  } catch (error) {
    showError(error, (code) => t("error.save", { code }));
  }
}
</script>

<template>
  <form class="form" @submit.prevent="submit">
    <div class="field">
      <span class="caption">{{ t("account.type_question") }}</span>
      <div class="types" role="radiogroup">
        <template v-for="group in groups" :key="group.key">
          <button
            v-for="{ type: kind, icon } in group.types"
            :key="kind"
            type="button"
            role="radio"
            class="type"
            :aria-checked="type === kind"
            :class="{ on: type === kind }"
            @click="pick(kind)"
          >
            <span class="type-top">
              <component :is="icon" :size="20" />
              <UiBadge v-if="group.key === 'debt'">{{ t("account.debt_mark") }}</UiBadge>
            </span>
            <span>{{ t(`account_type.${kind}`) }}</span>
          </button>
        </template>
      </div>
    </div>

    <label ref="nameField" class="field">
      <span class="caption">{{ t("account.name") }}</span>
      <UiTextField
        v-model="name"
        :invalid="tried && !name.trim()"
        :placeholder="t(`account.name_placeholder.${type}`)"
      />
    </label>

    <div class="balance">
      <label class="field amount">
        <span class="caption">{{ balanceCaption }}</span>
        <UiAmountField
          v-model="opening"
          :exponent="exponentOf(currency)"
          :currency="currency"
          placeholder="0"
        />
      </label>
      <label class="field">
        <span class="caption">{{ t("account.currency") }}</span>
        <UiSelect v-model="currency" :options="currencyOptions" />
      </label>
    </div>
    <p class="hint">{{ owed ? t("account.debt_hint") : t("account.money_hint") }}</p>

    <div class="actions">
      <UiButton v-if="cancel" @click="emit('cancel')">{{ cancel }}</UiButton>
      <UiButton type="submit" variant="primary">{{ t("account.create") }}</UiButton>
    </div>
  </form>
</template>

<style scoped>
.form {
  display: flex;
  flex-direction: column;
  gap: var(--space-4);
}
.field {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
  min-width: 0;
}
.caption {
  color: var(--muted);
  font-size: var(--text-sm);
}
.types {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: var(--space-2);
}
.type {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: var(--space-1);
  padding: var(--space-2) var(--space-3);
  border: 1px solid var(--rule);
  border-radius: var(--radius);
  background: var(--bg);
  color: var(--muted);
  font: inherit;
  font-size: var(--text-sm);
  line-height: 1.25;
  text-align: left;
  cursor: pointer;
}
.type:hover {
  border-color: var(--rule-strong);
  color: var(--fg);
}
.type.on {
  border-color: var(--accent);
  color: var(--fg);
}
/* The icon on the left, a debt tag across from it. */
.type-top {
  display: flex;
  align-self: stretch;
  justify-content: space-between;
  align-items: center;
}
.type.on svg {
  color: var(--accent);
}
.balance {
  display: grid;
  grid-template-columns: minmax(0, 1fr) 110px;
  gap: var(--space-3);
  align-items: end;
}
.amount :deep(.amount) {
  font-size: var(--text-lg);
  font-weight: 600;
}
.hint {
  margin: calc(-1 * var(--space-2)) 0 0;
  color: var(--muted);
  font-size: var(--text-sm);
}
.actions {
  display: flex;
  justify-content: flex-end;
  gap: var(--space-2);
}
</style>
