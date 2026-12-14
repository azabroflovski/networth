<script setup lang="ts">
import { PhArrowDownLeft, PhArrowUpRight, PhCaretLeft } from "@phosphor-icons/vue";
import { computed, nextTick, ref } from "vue";
import { RouterLink } from "vue-router";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import { failedToSave } from "@/app/notice";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox, { type Option } from "@/ui/UiCombobox.vue";
import UiField from "@/ui/UiField.vue";
import UiFigureField from "@/ui/UiFigureField.vue";
import UiForm from "@/ui/UiForm.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import { type DebtValues, newPersonName, type Way } from "./debt";
import { isOwn } from "@/accounts/own";
import { currencyOptions as currencyList } from "@/rates/choice";

// A debt that is there already, before any operation: the person's account
// opens with it as its opening balance, and no account of mine moves. Money
// given or got now is an operation, which the hint says. In two steps:
// which way, asked in words, then who and how much, the amount large.
// What is done with it is `save`'s; `cancel` names the way out.
const props = defineProps<{
  save: (values: DebtValues) => Promise<unknown>;
  cancel?: string;
}>();
const emit = defineEmits<{ cancel: [] }>();

const person = ref<string | null>(null);
const search = ref("");
const way = ref<Way | null>(null);
// The arrows of the person's page: money that went to them, came from them.
const ways = [
  { value: "owes_me" as const, icon: PhArrowUpRight },
  { value: "i_owe" as const, icon: PhArrowDownLeft },
];
const form = ref<HTMLElement>();

// The person takes the caret as the second step opens.
async function pick(chosen: Way) {
  way.value = chosen;
  await nextTick();
  form.value?.querySelector<HTMLInputElement>("input")?.focus();
}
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
  if (!way.value || !person.value || !amount.value || !currency.value) return;
  if (existing.value || saving.value) return;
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
  <div ref="form">
    <div v-if="!way" class="ways">
      <UiList plain>
        <UiListItem
          v-for="w in ways"
          :key="w.value"
          button
          :icon="w.icon"
          :title="t(`debt.way.${w.value}`)"
          :meta="t(`debt.way_hint.${w.value}`)"
          @click="pick(w.value)"
        />
      </UiList>
      <div v-if="cancel" class="ui-dialog-actions">
        <UiButton @click="emit('cancel')">{{ cancel }}</UiButton>
      </div>
    </div>

    <UiForm v-else @submit="submit">
      <button type="button" class="back" @click="way = null">
        <PhCaretLeft />{{ t(`debt.way.${way}`) }}
      </button>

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

      <UiField as="div" :label="t('entry.amount')">
        <UiFigureField
          v-model="amount"
          v-model:currency="currency"
          :currencies="currencyOptions"
          :invalid="tried && !amount"
          :aria-label="t('entry.amount')"
          placeholder="0"
        />
        <template #hint>
          <span v-if="existing" class="exists">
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
          <template v-else>{{ t("debt.new_hint") }}</template>
        </template>
      </UiField>

      <template #actions>
        <UiButton v-if="cancel" @click="emit('cancel')">{{ cancel }}</UiButton>
        <UiButton type="submit" variant="primary" :disabled="!!existing || saving">
          {{ t("debt.add") }}
        </UiButton>
      </template>
    </UiForm>
  </div>
</template>

<style scoped>
.ways {
  display: flex;
  flex-direction: column;
}
.ways .ui-dialog-actions {
  display: flex;
  margin-top: var(--space-5);
}
/* The way back to the question, quiet, over the fields. */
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
/* Such a debt is already kept: said in the text's colour, with a way to it. */
.exists {
  color: var(--fg);
}
.exists a {
  color: var(--accent);
}
</style>
