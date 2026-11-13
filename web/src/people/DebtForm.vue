<script setup lang="ts">
import { computed, ref } from "vue";
import { RouterLink } from "vue-router";
import { exponentOf, store } from "@/data";
import { t } from "@/i18n";
import { showError } from "@/notice";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox, { type Option } from "@/ui/UiCombobox.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiSelect from "@/ui/UiSelect.vue";
import { type DebtValues, newPersonName, type Way } from "./debt";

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
const amount = ref<string | null>(null);
const currency = ref("");
const tried = ref(false);
const saving = ref(false);

const currencyOptions = computed(() =>
  store.currencies.map((c) => ({ value: c.code, label: c.code, hint: c.name })),
);

const usedCurrency = computed(
  () =>
    store.accounts.find((a) => a.type !== "person")?.currency ??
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
    showError(error, (code) => t("error.save", { code }));
  } finally {
    saving.value = false;
  }
}
</script>

<template>
  <form class="form" @submit.prevent="submit">
    <div class="field">
      <span class="caption">
        {{ t("debt.who") }}
        <template v-if="newName"> · {{ t("debt.new_person") }}</template>
      </span>
      <UiCombobox
        v-model="person"
        v-model:search="search"
        :options="personChoices()"
        :invalid="tried && !person"
        :placeholder="t('entry.person_placeholder')"
      />
    </div>

    <div class="ways" role="radiogroup">
      <button
        v-for="w in ['owes_me', 'i_owe'] as const"
        :key="w"
        type="button"
        role="radio"
        :aria-checked="way === w"
        :class="{ on: way === w }"
        @click="way = w"
      >
        {{ t(`debt.way.${w}`) }}
      </button>
    </div>

    <div class="balance">
      <label class="field amount">
        <span class="caption">{{ t("entry.amount") }}</span>
        <UiAmountField
          v-model="amount"
          :exponent="exponentOf(currency)"
          :currency="currency"
          :invalid="tried && !amount"
          placeholder="0"
        />
      </label>
      <label class="field">
        <span class="caption">{{ t("account.currency") }}</span>
        <UiSelect v-model="currency" :options="currencyOptions" />
      </label>
    </div>

    <p v-if="existing" class="hint warn">
      {{ t("debt.exists", { currency }) }}
      <UiMoney
        :value="existing.balance"
        :currency="existing.currency"
        :exponent="exponentOf(existing.currency)"
        signed
      />.
      <RouterLink
        :to="{ name: 'person', params: { id: existing.person_id } }"
        @click="emit('cancel')"
        >{{ t("debt.open_person") }}</RouterLink
      >
    </p>
    <p v-else class="hint">{{ t("debt.new_hint") }}</p>

    <div class="actions">
      <UiButton v-if="cancel" @click="emit('cancel')">{{ cancel }}</UiButton>
      <UiButton type="submit" variant="primary" :disabled="!!existing || saving">
        {{ t("debt.add") }}
      </UiButton>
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
.ways {
  display: inline-flex;
  align-self: flex-start;
  padding: 2px;
  border-radius: var(--radius);
  background: var(--hover);
}
.ways button {
  padding: var(--space-1) var(--space-3);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  font: inherit;
  cursor: pointer;
}
.ways button:hover {
  color: var(--fg);
}
.ways button.on {
  background: var(--bg);
  color: var(--fg);
  font-weight: 500;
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
.hint.warn {
  color: var(--fg);
}
.hint a {
  color: var(--accent);
}
.actions {
  display: flex;
  justify-content: flex-end;
  gap: var(--space-2);
}
</style>
