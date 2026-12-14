<script setup lang="ts">
import { computed, nextTick, ref, watch } from "vue";
import type { Transaction } from "@/lib/api/types";
import { createCategory } from "@/workspace/categories";
import { createPerson } from "@/workspace/people";
import { exponentOf, toDecimal, toMinor } from "@/lib/money";
import { type PostInput, post, update } from "@/workspace/transactions";
import { store } from "@/workspace/store";
import { localDate } from "@/lib/dates";
import { example, locale, t } from "@/lib/i18n";
import { formatRate } from "@/rates/format";
import { failedToSave, showInfo } from "@/app/notice";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiDatePicker from "@/ui/UiDatePicker.vue";
import UiDialog from "@/ui/UiDialog.vue";
import UiField from "@/ui/UiField.vue";
import UiForm from "@/ui/UiForm.vue";
import UiSegmented from "@/ui/UiSegmented.vue";
import UiTagPicker from "@/ui/UiTagPicker.vue";
import UiTextField from "@/ui/UiTextField.vue";
import { inputOf } from "./draft";
import {
  draftOfForm,
  type EntryForm,
  type EntryKind,
  emptyForm,
  formOfTransaction,
  KINDS,
  rateOf,
  remainder,
} from "./form";
import { categoryChoices, personChoices, toAccountChoices } from "./choices";
import { accountOptions } from "./options";
import SplitLines from "./SplitLines.vue";
import { accountById, currencyOf, debtAction, materialize, newTag } from "./targets";

// The form for an operation, in a dialog: hidden until asked for, it stays
// open for a series of entries. On an account page that account comes
// first. Given a transaction it edits it instead: open, filled. The kind is
// a switch on top, in place of a title; expense unless changed.
const props = defineProps<{ accountId?: string; transaction?: Transaction }>();
const emit = defineEmits<{ close: [] }>();
const editing = props.transaction;
const personOf = (id: string) => accountById(id)?.person_id ?? null;

const defaultAccount = () => props.accountId ?? accountOptions.value[0]?.value ?? null;

const open = ref(!!editing);
const form = ref<EntryForm>(
  (editing && formOfTransaction(editing, personOf)) || emptyForm("expense", defaultAccount()),
);
const date = ref(editing?.occurred_on ?? localDate());
const tags = ref<string[]>([...(editing?.tag_ids ?? [])]);
const tried = ref(false);
const saving = ref(false);
const root = ref<HTMLElement>();
const splitLines = ref<{ focusLast: () => void }>();
const categorySearch = ref("");
const personSearch = ref("");

const currency = computed(() => currencyOf(form.value.accountId ?? ""));
const exponent = computed(() => (currency.value ? exponentOf(currency.value) : 2));
const toCurrency = computed(() =>
  form.value.kind === "transfer" ? currencyOf(form.value.toAccountId ?? "") : undefined,
);
const isExchange = computed(() => !!toCurrency.value && toCurrency.value !== currency.value);
const missing = (value: unknown) => tried.value && !value;

// An exchange always posts both amounts; a plain transfer has one.
watch(isExchange, (exchange) => {
  if (!exchange) form.value.toAmount = null;
});

const rate = computed(() => {
  const { amount, toAmount } = form.value;
  if (!isExchange.value || !amount || !toAmount || !currency.value || !toCurrency.value)
    return null;
  const r = rateOf(
    { amount, currency: currency.value, exponent: exponent.value },
    { amount: toAmount, currency: toCurrency.value, exponent: exponentOf(toCurrency.value) },
  );
  if (!r) return null;
  return t("entry.rate", { ...r, rate: formatRate(r.rate, locale.value) });
});

const left = computed(() => (form.value.split ? remainder(form.value, exponent.value) : null));

// The account's caption says which way money goes: out of it (an expense,
// a transfer, a debt given) or into it (an income, a debt got).
const accountCaption = computed(() => {
  const { kind, direction } = form.value;
  const into = kind === "income" || (kind === "debt" && direction === "from");
  return into ? t("entry.to_account") : t("entry.from_account");
});

const kinds = computed(() => KINDS.map((kind) => ({ value: kind, label: t(`type.${kind}`) })));

// Said after each entry of a series, until the next one is typed.
const saved = ref(false);
watch(
  () => [form.value.amount, form.value.description],
  () => (saved.value = false),
);

// Picked on the switch (or Alt+1…4 from anywhere in the form). The amount
// and the description survive a change of mind.
function setKind(kind: EntryKind) {
  if (form.value.kind === kind) return;
  form.value = {
    ...emptyForm(kind, form.value.accountId),
    amount: form.value.amount,
    description: form.value.description,
  };
  tried.value = false;
}

const category = computed({
  get: () => form.value.categoryId,
  set: (value: string | null) => {
    pickCategory(value).catch(failedToSave);
  },
});

async function pickCategory(value: string | null) {
  const kind = form.value.kind === "income" ? "income" : "expense";
  if (value?.startsWith("new:")) {
    form.value.categoryId = (await createCategory(value.slice(4), kind)).id;
  } else {
    form.value.categoryId = value;
  }
}

const person = computed({
  get: () => form.value.personId,
  set: (value: string | null) => {
    if (!value?.startsWith("new:")) {
      form.value.personId = value;
      return;
    }
    createPerson(value.slice(4))
      .then((p) => (form.value.personId = p.id))
      .catch(failedToSave);
  },
});

// What giving or getting means with this person: "lend" or "pay back"
// follows who owes whom now; before a person is chosen, lending and
// borrowing. The way is a field of its own, over the person.
function debtCaption(direction: "to" | "from") {
  const { personId } = form.value;
  if (!personId) return t(direction === "to" ? "entry.lend" : "entry.borrow");
  return t(`entry.${debtAction(personId, direction, currency.value, editedBefore.value)}`);
}

// Editing, the balance with the person before this operation, as the server
// read it: the balance now already holds what is being changed.
const editedBefore = computed(() => {
  const debt = editing?.debts.find(
    (d) => d.person_id === form.value.personId && d.currency === currency.value,
  );
  if (!debt) return undefined;
  const digits = exponentOf(debt.currency);
  return toDecimal(toMinor(debt.balance_after, digits) - toMinor(debt.amount, digits), digits);
});

const debtWays = computed(() =>
  (["to", "from"] as const).map((direction) => ({
    value: direction,
    label: debtCaption(direction),
  })),
);

// A split starts with the category chosen so far holding the whole total.
function toggleSplit() {
  const f = form.value;
  if (f.split) {
    f.categoryId = f.lines[0]?.categoryId ?? f.categoryId;
    f.lines = [];
    f.split = false;
    return;
  }
  f.lines = [
    { categoryId: f.categoryId, amount: f.amount },
    { categoryId: null, amount: null },
  ];
  f.split = true;
  splitLines.value?.focusLast();
}

function focus() {
  root.value?.querySelector<HTMLInputElement>(".lead input")?.focus();
}

// The form as an operation to post, or null if it is incomplete.
async function prepare(): Promise<PostInput | null> {
  tried.value = true;
  const draft = draftOfForm(form.value, exponent.value);
  if (!draft) return null;
  return inputOf(await materialize(draft), currencyOf, {
    occurred_on: date.value,
    tag_ids: tags.value,
  });
}

// The next entry keeps the kind, the account and the date: a series is
// usually typed from one card and one day after another.
function reset() {
  form.value = emptyForm(form.value.kind, form.value.accountId);
  tried.value = false;
  tags.value = [];
  categorySearch.value = "";
  personSearch.value = "";
  focus();
}

// The list below shows a month or a filter: what is saved outside it is said,
// not lost silently.
function noteHidden(posted: Transaction[]) {
  const hidden = posted.filter((tx) => !store.transactions.some((x) => x.id === tx.id)).length;
  if (hidden) showInfo(t("entry.hidden", { count: hidden }));
}

async function submit() {
  if (saving.value) return;
  saving.value = true;
  try {
    if (editing) {
      const input = await prepare();
      if (!input) return;
      await update(editing, input);
      emit("close");
      return;
    }
    const input = await prepare();
    if (!input) return;
    noteHidden([await post(input)]);
    reset();
    await nextTick();
    saved.value = true;
  } catch (error) {
    failedToSave(error);
  } finally {
    saving.value = false;
  }
}

// A new example each time the form opens.
const descriptionExample = ref(example("description"));

// The account kept may be gone, or there was none when the form was made
// (the first one added since): then it starts from the usual one.
async function show(kind?: EntryKind, preset: Partial<EntryForm> = {}) {
  descriptionExample.value = example("description");
  // The page's account (an account's operations) first, each time.
  const kept =
    !props.accountId && accountOptions.value.some((o) => o.value === form.value.accountId);
  if (!kept) form.value = { ...form.value, accountId: defaultAccount() };
  if (kind) setKind(kind);
  form.value = { ...form.value, ...preset };
  open.value = true;
  await nextTick();
  focus();
}

function close() {
  if (editing) {
    emit("close");
    return;
  }
  open.value = false;
  form.value = emptyForm(form.value.kind, form.value.accountId);
  tags.value = [];
  saved.value = false;
  tried.value = false;
}

// Closed by its ✕, Escape or a click beside it.
function onOpen(now: boolean) {
  if (!now) close();
}

async function onOpened(event: Event) {
  event.preventDefault();
  await nextTick();
  focus();
}

function onKey(event: KeyboardEvent) {
  if (event.defaultPrevented) return;
  const n = Number(event.code.replace("Digit", ""));
  if (event.altKey && n >= 1 && n <= KINDS.length) {
    event.preventDefault();
    setKind(KINDS[n - 1]!);
  } else if (event.key === "Enter") {
    event.preventDefault();
    submit();
  }
}

// `isOpen`: the page hides its own "add" button while the form is there.
defineExpose({ open: show, isOpen: open });
</script>

<template>
  <UiDialog
    :open="open"
    :title="editing ? t('entry.edit_title') : t('entry.new_title')"
    hide-title
    @update:open="onOpen"
    @open-auto-focus="onOpened"
  >
    <div ref="root" class="entry" @keydown="onKey">
      <UiForm class="entry-form" @submit="submit">
        <!-- The kind in place of a title, clear of the dialog's cross. -->
        <UiSegmented
          class="kinds"
          :model-value="form.kind"
          :options="kinds"
          @update:model-value="setKind"
        />

        <!-- The amount large; under it what it was, in the person's words. -->
        <div class="lead">
          <UiAmountField
            v-model="form.amount"
            figure
            :aria-label="form.split ? t('entry.total') : t('entry.amount')"
            :exponent="exponent"
            :currency="currency"
            :invalid="missing(form.amount)"
            placeholder="0"
          />
          <UiTextField
            v-model="form.description"
            class="description"
            :placeholder="
              form.kind === 'expense'
                ? t('entry.description_placeholder', { example: descriptionExample })
                : t('transaction.description')
            "
          />
        </div>

        <!-- A debt: which way, in words, then with whom. -->
        <UiSegmented v-if="form.kind === 'debt'" v-model="form.direction" :options="debtWays" />

        <SplitLines
          v-if="form.split"
          ref="splitLines"
          v-model="form.lines"
          :kind="form.kind === 'income' ? 'income' : 'expense'"
          :exponent="exponent"
          :currency="currency"
          :left="left"
          :tried="tried"
        />

        <!-- What it was and where the money went, side by side. -->
        <div class="pair">
          <UiField
            v-if="form.kind === 'debt'"
            inset
            :label="t(form.direction === 'to' ? 'entry.to_whom' : 'entry.from_whom')"
          >
            <UiCombobox
              v-model="person"
              v-model:search="personSearch"
              :options="personChoices(personSearch)"
              :invalid="missing(form.personId)"
              :placeholder="t('entry.person_placeholder')"
            />
          </UiField>
          <UiField
            v-else-if="form.kind !== 'transfer' && !form.split"
            inset
            :label="t('entry.category')"
          >
            <UiCombobox
              v-model="category"
              v-model:search="categorySearch"
              :options="
                categoryChoices(form.kind === 'income' ? 'income' : 'expense', categorySearch)
              "
              :none="t('transaction.no_category')"
            />
          </UiField>
          <UiField inset :label="accountCaption">
            <UiCombobox
              v-model="form.accountId"
              :options="accountOptions"
              :invalid="missing(form.accountId)"
            />
          </UiField>
          <UiField v-if="form.kind === 'transfer'" inset :label="t('entry.to_account')">
            <UiCombobox
              v-model="form.toAccountId"
              :options="toAccountChoices(form.accountId, currency)"
              :invalid="missing(form.toAccountId)"
            />
          </UiField>
        </div>

        <UiField v-if="isExchange" inset :label="t('entry.to_amount')" :hint="rate ?? undefined">
          <UiAmountField
            v-model="form.toAmount"
            :exponent="toCurrency ? exponentOf(toCurrency) : 2"
            :currency="toCurrency"
            :invalid="missing(form.toAmount)"
            placeholder="0"
          />
        </UiField>

        <p v-if="saved" class="saved" role="status">{{ t("entry.saved") }}</p>

        <!-- What is rare, as chips: the day, tags, a split receipt; the
             button on the same line. -->
        <div class="foot">
          <div class="chips">
            <UiDatePicker v-model="date" with-icon />
            <UiTagPicker
              v-model="tags"
              :tags="store.tags"
              :create="newTag"
              :placeholder="t('entry.tags')"
            />
            <button
              v-if="form.kind === 'expense' || form.split"
              type="button"
              class="chip"
              @click="toggleSplit"
            >
              {{ form.split ? t("entry.unsplit") : t("entry.split") }}
            </button>
          </div>
          <UiButton type="submit" variant="primary" class="submit" :disabled="saving">
            {{ editing ? t("edit.save") : t("entry.submit") }}
          </UiButton>
        </div>
      </UiForm>
    </div>
  </UiDialog>
</template>

<style scoped>
.entry-form {
  gap: var(--space-4);
}
/* Clear of the cross in the corner; the four share the width when narrow. */
.kinds {
  justify-self: start;
  margin-right: 40px;
}
.lead {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
  margin-top: var(--space-2);
}
/* One field takes the line; two share it. */
.pair {
  display: grid;
  grid-auto-columns: minmax(0, 1fr);
  grid-auto-flow: column;
  gap: var(--space-3);
}
.foot {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  margin-top: var(--space-2);
}
.chips {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2);
}
/* The day, the tags and the split drawn alike: soft chips a button's height
   apart from the fields. */
.chip,
.foot .chips :deep(.date-trigger),
.foot .chips :deep(.tag-trigger) {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 36px;
  margin: 0;
  padding: 0 var(--space-3);
  border: 0;
  border-radius: var(--radius);
  background: var(--hover);
  color: var(--secondary);
  font: inherit;
  font-size: var(--text);
  cursor: pointer;
}
.chip:hover,
.foot .chips :deep(.date-trigger:hover),
.foot .chips :deep(.date-trigger[data-state="open"]),
.foot .chips :deep(.tag-trigger:hover),
.foot .chips :deep(.tag-trigger[data-state="open"]) {
  background: var(--hover-strong);
  color: var(--fg);
}
.foot .chips :deep(svg) {
  width: 16px;
  height: 16px;
}
.submit {
  height: 48px;
  padding: 0 var(--space-5);
  border-radius: var(--radius-lg);
  font-weight: 500;
}
/* Said over the chips after an entry of a series. */
.saved {
  margin: 0;
  color: var(--income);
  font-size: var(--text-meta);
}
@media (max-width: 599px) {
  .kinds {
    display: flex;
    justify-self: stretch;
  }
  .kinds :deep(button) {
    flex: 1;
    padding-inline: var(--space-2);
  }
  .pair {
    grid-auto-flow: row;
  }
  .submit {
    flex: 1 0 100%;
    height: 52px;
  }
}
</style>
