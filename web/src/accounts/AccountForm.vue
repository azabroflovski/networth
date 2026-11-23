<script setup lang="ts">
import { computed, onMounted, ref } from "vue";
import { type AccountValues, isOwed, KIND_GROUPS as groups, type Kind } from "./kinds";
import { exponentOf } from "@/lib/money";
import { store } from "@/workspace/store";
import { localCurrency } from "@/lib/money";
import { example, t } from "@/lib/i18n";
import { failedToSave } from "@/ui/notice";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiBadge from "@/ui/UiBadge.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiField from "@/ui/UiField.vue";
import UiFieldGroup from "@/ui/UiFieldGroup.vue";
import UiFieldRow from "@/ui/UiFieldRow.vue";
import UiForm from "@/ui/UiForm.vue";
import UiTextField from "@/ui/UiTextField.vue";
import { isOwn } from "./own";
import { currencyOptions as currencyList } from "@/rates/choice";

// An account's fields, checked; what is done with them is `save`'s (make
// the account, or keep it in a draft). `initial` fills them (a change);
// `action` names the button, `cancel` the way out (without it there is
// none); `embedded`: in a page, where the page's own button is the main one.
const props = defineProps<{
  save: (values: AccountValues) => Promise<unknown>;
  initial?: Partial<AccountValues>;
  action?: string;
  cancel?: string;
  embedded?: boolean;
}>();
const emit = defineEmits<{ cancel: [] }>();

const currencyOptions = computed(() => currencyList());

const name = ref(props.initial?.name ?? "");
const type = ref<Kind>(props.initial?.type ?? "card");
// A name example for each type, taken once when the form opens.
const nameExamples: Record<Kind, string> = {
  cash: example("account_cash"),
  bank: example("account_bank"),
  card: example("account_card"),
  deposit: example("account_deposit"),
  savings: example("account_savings"),
  credit_card: example("account_credit_card"),
  loan: example("account_loan"),
};
const currency = ref("");
const opening = ref<string | null>(props.initial?.opening_balance ?? null);
const saving = ref(false);
const tried = ref(false);
const nameField = ref<{ $el: HTMLElement }>();

const owed = computed(() => isOwed(type.value));
const balanceCaption = computed(() =>
  owed.value
    ? t(`account.balance.${type.value as "credit_card" | "loan"}`)
    : t("account.opening_balance"),
);

const known = (code: string | null | undefined) =>
  store.currencies.find((c) => c.code === code)?.code;

// The currency of the accounts there are, else of where the person is.
const usedCurrency = computed(() => {
  const own = store.accounts.find(isOwn)?.currency;
  const local = localCurrency(Intl.DateTimeFormat().resolvedOptions().timeZone);
  return known(own) ?? known(local) ?? known("USD") ?? store.currencies[0]?.code ?? "";
});
currency.value = props.initial?.currency ?? usedCurrency.value;

function focusName() {
  nameField.value?.$el.querySelector("input")?.focus();
}
onMounted(focusName);

function pick(kind: Kind) {
  type.value = kind;
  focusName();
}

async function submit() {
  tried.value = true;
  if (!name.value.trim() || !currency.value || saving.value) return;
  saving.value = true;
  try {
    await props.save({
      name: name.value.trim(),
      type: type.value,
      currency: currency.value,
      opening_balance: opening.value ?? "0",
    });
  } catch (error) {
    failedToSave(error);
  } finally {
    saving.value = false;
  }
}
</script>

<template>
  <UiForm @submit="submit">
    <UiFieldGroup>
      <UiField as="div" :label="t('account.type_question')">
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
      </UiField>
      <UiField ref="nameField" :label="t('account.name')">
        <UiTextField
          v-model="name"
          :invalid="tried && !name.trim()"
          :placeholder="t('account.name_placeholder', { example: nameExamples[type] })"
        />
      </UiField>
    </UiFieldGroup>

    <UiFieldRow
      columns="minmax(0, 1fr) 110px"
      :hint="owed ? t('account.debt_hint') : t('account.money_hint')"
    >
      <UiField class="amount" :label="balanceCaption">
        <UiAmountField
          v-model="opening"
          :exponent="exponentOf(currency)"
          :currency="currency"
          placeholder="0"
        />
      </UiField>
      <UiField :label="t('account.currency')">
        <UiCombobox v-model="currency" :options="currencyOptions" />
      </UiField>
    </UiFieldRow>

    <template #actions>
      <UiButton v-if="cancel" @click="emit('cancel')">{{ cancel }}</UiButton>
      <UiButton type="submit" :variant="embedded ? 'default' : 'primary'" :disabled="saving">
        {{ action ?? t("account.create") }}
      </UiButton>
    </template>
  </UiForm>
</template>

<style scoped>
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
  border: 0;
  border-radius: var(--radius);
  background: var(--field);
  color: var(--fg);
  font: inherit;
  font-size: var(--text-sm);
  line-height: 1.25;
  text-align: left;
  cursor: pointer;
}
/* Filled as the fields, not framed; the chosen one in a soft accent. */
.type:hover {
  background: var(--field-hover);
}
.type.on {
  background: color-mix(in oklch, var(--accent) 12%, transparent);
}
/* The icon on the left, a debt tag across from it. */
.type-top {
  display: flex;
  align-self: stretch;
  justify-content: space-between;
  align-items: center;
}
.type svg {
  color: var(--muted);
}
.type.on svg {
  color: var(--accent);
}
.amount :deep(.amount) {
  font-size: var(--text-lg);
  font-weight: 600;
}
</style>
