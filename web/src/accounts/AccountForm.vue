<script setup lang="ts">
import { PhCaretLeft } from "@phosphor-icons/vue";
import { computed, nextTick, ref } from "vue";
import { type AccountValues, isOwed, KIND_GROUPS as groups, type Kind } from "./kinds";
import { localCurrency } from "@/lib/money";
import { store } from "@/workspace/store";
import { example, t } from "@/lib/i18n";
import { failedToSave } from "@/app/notice";
import UiButton from "@/ui/UiButton.vue";
import UiField from "@/ui/UiField.vue";
import UiForm from "@/ui/UiForm.vue";
import UiFigureField from "@/ui/UiFigureField.vue";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import UiTextField from "@/ui/UiTextField.vue";
import { isOwn } from "./own";
import { currencyOptions as currencyList } from "@/rates/choice";

// An account in two steps: its kind first, from a list (everything else
// follows from it: the name's example, what the amount is called), then its
// name and balance, the currency a code after the amount. What is done with
// the values is `save`'s (make the account, or keep it in a draft).
// `initial` fills them (a change) and starts at the second step; `action`
// names the button, `cancel` the way out (without it there is none);
// `embedded`: in a page, where the page's own button is the main one.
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
const type = ref<Kind | null>(props.initial?.type ?? null);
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
const opening = ref<string | null>(props.initial?.opening_balance ?? "0");
const saving = ref(false);
const tried = ref(false);
const form = ref<HTMLElement>();

const owed = computed(() => !!type.value && isOwed(type.value));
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

// The name takes the caret as the second step opens.
async function pick(kind: Kind) {
  type.value = kind;
  await nextTick();
  form.value?.querySelector<HTMLInputElement>(".account-name input, input.account-name")?.focus();
}
if (props.initial?.type) void pick(props.initial.type);

async function submit() {
  tried.value = true;
  if (!type.value || !name.value.trim() || !currency.value || saving.value) return;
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
  <div ref="form">
    <!-- The kind: what one has, then what one owes, under its own word. -->
    <div v-if="!type" class="kinds">
      <template v-for="group in groups" :key="group.key">
        <p v-if="group.key === 'debt'" class="group">{{ t("account.group_debt") }}</p>
        <UiList plain>
          <UiListItem
            v-for="{ type: kind, icon } in group.types"
            :key="kind"
            button
            :icon="icon"
            :title="t(`account_type.${kind}`)"
            @click="pick(kind)"
          />
        </UiList>
      </template>
      <div v-if="cancel" class="ui-dialog-actions kinds-cancel">
        <UiButton @click="emit('cancel')">{{ cancel }}</UiButton>
      </div>
    </div>

    <UiForm v-else @submit="submit">
      <button type="button" class="back" @click="type = null">
        <PhCaretLeft />{{ t(`account_type.${type}`) }}
      </button>

      <UiField :label="t('account.name')">
        <UiTextField
          v-model="name"
          class="account-name"
          :invalid="tried && !name.trim()"
          :placeholder="t('account.name_placeholder', { example: nameExamples[type] })"
        />
      </UiField>

      <UiField
        as="div"
        :label="balanceCaption"
        :hint="owed ? t('account.debt_hint') : t('account.money_hint')"
      >
        <UiFigureField
          v-model="opening"
          v-model:currency="currency"
          :currencies="currencyOptions"
          :aria-label="balanceCaption"
        />
      </UiField>

      <template #actions>
        <UiButton v-if="cancel" @click="emit('cancel')">{{ cancel }}</UiButton>
        <UiButton type="submit" :variant="embedded ? 'default' : 'primary'" :disabled="saving">
          {{ action ?? t("account.create") }}
        </UiButton>
      </template>
    </UiForm>
  </div>
</template>

<style scoped>
.kinds {
  display: flex;
  flex-direction: column;
}
.group {
  margin: var(--space-4) 0 var(--space-1);
  color: var(--muted);
  font-size: var(--text-meta);
}
.kinds-cancel {
  display: flex;
  margin-top: var(--space-5);
}
/* The way back to the kinds, quiet, over the fields. */
.back {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  justify-self: start;
  padding: 0;
  border: 0;
  background: none;
  color: var(--muted);
  font: inherit;
  cursor: pointer;
}
.back:hover {
  color: var(--fg);
}
</style>
