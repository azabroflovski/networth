<script setup lang="ts">
import { computed, ref } from "vue";
import { RouterLink } from "vue-router";
import { exponentOf } from "@/lib/money";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import { failedToSave } from "@/ui/notice";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox, { type Option } from "@/ui/UiCombobox.vue";
import UiField from "@/ui/UiField.vue";
import UiFieldGroup from "@/ui/UiFieldGroup.vue";
import UiFieldRow from "@/ui/UiFieldRow.vue";
import UiForm from "@/ui/UiForm.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiSegmented from "@/ui/UiSegmented.vue";
import { type DebtValues, newPersonName, type Way } from "./debt";
import { isOwn } from "@/accounts/own";
import { currencyOptions as currencyList } from "@/rates/choice";

// A debt that is there already, before any operation: the person's account
// opens with it as its opening balance, and no account of mine moves. Money
// given or got now is an operation, which the hint says.
// What is done with it is `save`'s; `cancel` names the way out.
const props = defineProps<{
  save: (values: DebtValues) => Promise<unknown>;
  cancel?: string;
}>();
const emit = defineEmits<{ cancel: [] }>();

const person = ref<string | null>(null);
const search = ref("");
const way = ref<Way>("owes_me");
const ways = (["owes_me", "i_owe"] as const).map((w) => ({ value: w, label: t(`debt.way.${w}`) }));
const amount = ref<string | null>(null);
const currency = ref("");
const tried = ref(false);
const saving = ref(false);

const currencyOptions = computed(() => currencyList());

const usedCurrency = computed(
  () =>
    store.accounts.find(isOwn)?.currency ??
    store.currencies.find((c) => c.code === "UZS")?.code ??
    store.currencies[0]?.code ??
    "",
);

currency.value = usedCurrency.value;

// A new person is a "new:<name>" choice until the debt is added. Once
// chosen it reads as the bare name, so the field shows who, not the offer.
const newName = computed(() => (person.value ? newPersonName(person.value) : null));

function personChoices(): Option[] {
  const options: Option[] = store.people.map((p) => ({ value: p.id, label: p.name }));
  if (newName.value) options.push({ value: person.value!, label: newName.value });
  const name = search.value.trim();
  if (name && !options.some((o) => o.label.toLowerCase() === name.toLowerCase()))
    options.push({ value: `new:${name}`, label: t("entry.new_person", { name }) });
  return options;
}

// A person has one account per currency: a debt there already is changed
// on their page, not added twice.
const existing = computed(() => {
  const id = person.value;
  if (!id || id.startsWith("new:")) return undefined;
  return store.accounts.find(
    (a) => a.person_id === id && a.currency === currency.value && !a.archived_at,
  );
});

async function submit() {
  tried.value = true;
  if (!person.value || !amount.value || !currency.value || existing.value || saving.value) return;
  saving.value = true;
  try {
    await props.save({
      person: person.value,
      way: way.value,
      amount: amount.value,
      currency: currency.value,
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
      <UiField as="div">
        <template #label>
          {{ t("debt.who") }}
          <template v-if="newName"> · {{ t("debt.new_person") }}</template>
        </template>
        <UiCombobox
          v-model="person"
          v-model:search="search"
          :options="personChoices()"
          :invalid="tried && !person"
          :placeholder="t('entry.person_placeholder')"
        />
      </UiField>
      <UiSegmented v-model="way" :options="ways" class="ways" />
    </UiFieldGroup>

    <UiFieldRow columns="minmax(0, 1fr) 110px" :hint="existing ? undefined : t('debt.new_hint')">
      <UiField class="amount" :label="t('entry.amount')">
        <UiAmountField
          v-model="amount"
          :exponent="exponentOf(currency)"
          :currency="currency"
          :invalid="tried && !amount"
          placeholder="0"
        />
      </UiField>
      <UiField as="div" :label="t('account.currency')">
        <UiCombobox v-model="currency" :options="currencyOptions" />
      </UiField>
      <template v-if="existing" #hint>
        <span class="exists">
          {{ t("debt.exists", { currency }) }}
          <UiMoney
            format="full"
            :value="existing.balance"
            :currency="existing.currency"
            sign="always"
          />.
          <RouterLink
            :to="{ name: 'person', params: { id: existing.person_id } }"
            @click="emit('cancel')"
            >{{ t("debt.open_person") }}</RouterLink
          >
        </span>
      </template>
    </UiFieldRow>

    <template #actions>
      <UiButton v-if="cancel" @click="emit('cancel')">{{ cancel }}</UiButton>
      <UiButton type="submit" variant="primary" :disabled="!!existing || saving">
        {{ t("debt.add") }}
      </UiButton>
    </template>
  </UiForm>
</template>

<style scoped>
.ways {
  justify-self: start;
}
.amount :deep(.amount) {
  font-size: var(--text-lg);
  font-weight: 600;
}
/* Such a debt is already kept: said in the text's colour, with a way to it. */
.exists {
  color: var(--fg);
}
.exists a {
  color: var(--accent);
}
</style>
