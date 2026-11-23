<script setup lang="ts">
import { PhX } from "@phosphor-icons/vue";
import { computed, nextTick, onMounted, ref, watch } from "vue";
import type { Transaction } from "@/lib/api/types";
import { createCategory } from "@/workspace/categories";
import { createPerson } from "@/workspace/people";
import { exponentOf } from "@/lib/money";
import type { PostInput } from "@/workspace/transactions";
import { post, update } from "@/workspace/transactions";
import { store } from "@/workspace/store";
import { localDate } from "@/lib/dates";
import { example, locale, t } from "@/lib/i18n";
import { toDecimal, toMinor } from "@/lib/money";
import { formatRate } from "@/rates/format";
import { failedToSave, showInfo } from "@/ui/notice";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiDatePicker from "@/ui/UiDatePicker.vue";
import UiField from "@/ui/UiField.vue";
import UiFieldRow from "@/ui/UiFieldRow.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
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
import EntryQueue from "./EntryQueue.vue";
import { accountOptions } from "./options";
import SplitLines from "./SplitLines.vue";
import { useEntryQueue } from "./useEntryQueue";
import { accountById, currencyOf, debtAction, materialize, newTag } from "./targets";

// The form above the list: hidden until asked for, it stays open for a
// series of entries. On an account page that account comes first. Given a
// transaction it edits it instead, in place of its row: open, filled, one
// operation and no queue.
const props = defineProps<{ accountId?: string; transaction?: Transaction }>();
const emit = defineEmits<{ close: [] }>();
const editing = props.transaction;
// What the form is for, said first: a new operation, or which one changes.
const heading = computed(() =>
  editing
    ? t("entry.edit_title", { title: editing.description ?? t(`type.${form.value.kind}`) })
    : t("entry.new_title"),
);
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

// Field captions follow the kind: money leaves or comes into my account.
const accountCaption = computed(() => {
  if (form.value.kind === "income") return t("entry.to_account");
  if (form.value.kind === "debt") return t("entry.account");
  return t("entry.from_account");
});

// Kind tabs, also Alt+1…4 from anywhere in the form. The amount and the
// description survive a change of mind.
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
  } else if (value?.startsWith("acc:")) {
    setKind("transfer");
    form.value.toAccountId = value.slice(4);
    focusTarget();
  } else if (value?.startsWith("person:")) {
    setKind("debt");
    form.value.personId = value.slice(7);
    form.value.direction = kind === "income" ? "from" : "to";
    focusTarget();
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
// follows who owes whom now. Before a person is chosen, "to whom".
// The caption is the switch: its menu offers both ways in these words.
function debtCaption(direction: "to" | "from") {
  const { personId } = form.value;
  if (!personId) return t(direction === "to" ? "entry.to_whom" : "entry.from_whom");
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

const debtWays = computed<MenuItem[]>(() =>
  (["to", "from"] as const).map((direction) => ({
    label: debtCaption(direction),
    checked: form.value.direction === direction,
    select: () => (form.value.direction = direction),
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

// Once the kind switched the category field is gone: the description is
// next, and the keys stay in the form.
async function focusTarget() {
  await nextTick();
  root.value?.querySelector<HTMLInputElement>(".description")?.focus();
}

function focus() {
  root.value?.querySelector<HTMLInputElement>(".amount-main input")?.focus();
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

const { queue, add: addToQueue, send: sendQueue } = useEntryQueue();

// Moves the entry into the queue; false if it is incomplete.
async function enqueue(): Promise<boolean> {
  const input = await prepare();
  if (!input) return false;
  addToQueue(input);
  reset();
  return true;
}

async function hold() {
  if (!saving.value) await enqueue().catch(failedToSave);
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
    if (queue.value.length === 0) {
      const input = await prepare();
      if (!input) return;
      noteHidden([await post(input)]);
      reset();
      return;
    }
    // With a queue, Enter sends it, the filled entry included.
    if (form.value.amount && !(await enqueue())) return;
    noteHidden(await sendQueue());
    focus();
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
  const kept = accountOptions.value.some((o) => o.value === form.value.accountId);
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
  tried.value = false;
}

function onKey(event: KeyboardEvent) {
  if (event.defaultPrevented) return;
  const n = Number(event.code.replace("Digit", ""));
  if (event.altKey && n >= 1 && n <= KINDS.length) {
    event.preventDefault();
    setKind(KINDS[n - 1]!);
  } else if (event.key === "Escape") {
    close();
  } else if (event.key === "Enter") {
    event.preventDefault();
    if (event.shiftKey && !editing) hold();
    else submit();
  }
}

onMounted(() => {
  if (editing) focus();
});

// `isOpen`: the page hides its own "add" button while the form is there.
defineExpose({ open: show, isOpen: open });
</script>

<template>
  <section v-if="open" ref="root" class="entry" @keydown="onKey">
    <header class="head">
      <h2 class="title">{{ heading }}</h2>
      <UiButton icon v-tip="t('entry.close')" :aria-label="t('entry.close')" @click="close">
        <PhX />
      </UiButton>
    </header>
    <div class="kinds" role="tablist">
      <button
        v-for="(kind, i) in KINDS"
        :key="kind"
        v-tip="`${t(`type.${kind}`)} · Alt+${i + 1}`"
        type="button"
        role="tab"
        :aria-selected="form.kind === kind"
        :class="{ on: form.kind === kind }"
        @click="setKind(kind)"
      >
        {{ t(`type.${kind}`) }}
      </button>
    </div>

    <UiFieldRow columns="var(--amount-w) minmax(0, 1fr) minmax(0, 1fr)">
      <UiField class="amount-main" :label="form.split ? t('entry.total') : t('entry.amount')">
        <UiAmountField
          large
          v-model="form.amount"
          :exponent="exponent"
          :currency="currency"
          :invalid="missing(form.amount)"
          placeholder="0"
        />
      </UiField>

      <UiField as="div" :label="accountCaption">
        <UiCombobox
          v-model="form.accountId"
          :options="accountOptions"
          :invalid="missing(form.accountId)"
          :placeholder="t('entry.account')"
        />
      </UiField>

      <UiField v-if="form.kind === 'transfer'" as="div" :label="t('entry.to_account')">
        <UiCombobox
          v-model="form.toAccountId"
          :options="toAccountChoices(form.accountId, currency)"
          :invalid="missing(form.toAccountId)"
          :placeholder="t('entry.account')"
        />
      </UiField>

      <UiField v-else-if="form.kind === 'debt'" as="div">
        <template #label>
          <UiMenu :items="debtWays" trigger="text" caret class="way">
            {{ debtCaption(form.direction) }}
          </UiMenu>
        </template>
        <UiCombobox
          v-model="person"
          v-model:search="personSearch"
          :options="personChoices(personSearch)"
          :invalid="missing(form.personId)"
          :placeholder="t('entry.person_placeholder')"
        />
      </UiField>

      <UiField v-else-if="!form.split" as="div" :label="t('entry.category')">
        <UiCombobox
          v-model="category"
          v-model:search="categorySearch"
          :options="
            categoryChoices(
              form.kind === 'income' ? 'income' : 'expense',
              categorySearch,
              form.accountId,
            )
          "
          :placeholder="t('entry.category_placeholder')"
          :none="t('transaction.no_category')"
        />
      </UiField>
      <span v-else class="note split-note">{{ t("entry.split_below") }}</span>
    </UiFieldRow>

    <UiFieldRow v-if="isExchange" columns="var(--amount-w) minmax(0, 1fr) minmax(0, 1fr)">
      <UiField :label="t('entry.to_amount')">
        <UiAmountField
          v-model="form.toAmount"
          :exponent="toCurrency ? exponentOf(toCurrency) : 2"
          :currency="toCurrency"
          :invalid="missing(form.toAmount)"
          placeholder="0"
        />
      </UiField>
      <span class="note rate">{{ rate }}</span>
    </UiFieldRow>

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

    <UiTextField
      v-model="form.description"
      class="description"
      :placeholder="t('entry.description_placeholder', { example: descriptionExample })"
    />

    <div class="extras">
      <UiDatePicker v-model="date" with-icon chip />
      <span class="sep" />
      <UiTagPicker
        v-model="tags"
        :tags="store.tags"
        :create="newTag"
        :placeholder="t('entry.tags')"
      />
      <button
        v-if="form.kind === 'expense' || form.kind === 'income'"
        type="button"
        class="link split-toggle"
        @click="toggleSplit"
      >
        {{ form.split ? t("entry.unsplit") : t("entry.split") }}
      </button>
    </div>

    <EntryQueue v-if="queue.length" v-model="queue" />

    <footer class="foot">
      <span v-if="editing" class="muted">{{ t("entry.hint_edit") }}</span>
      <span v-else class="muted">
        {{ queue.length ? t("entry.hint_send") : t("entry.hint_enter") }} ·
        {{ t("entry.hint_queue") }}
      </span>
      <span class="foot-actions">
        <UiButton v-if="editing" @click="close">{{ t("edit.cancel") }}</UiButton>
        <UiButton variant="primary" :disabled="saving" @click="submit">
          {{
            editing
              ? t("edit.save")
              : queue.length
                ? t("entry.submit_all", { count: queue.length + (form.amount ? 1 : 0) })
                : t("entry.submit")
          }}
        </UiButton>
      </span>
    </footer>
  </section>
</template>

<style scoped>
.entry {
  --amount-w: 220px;
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
  margin-bottom: var(--space-5);
  padding: var(--space-3) var(--space-4) var(--space-4);
  border: 1px solid var(--rule);
  border-radius: calc(var(--radius) + 2px);
}
.head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-right: calc(-1 * var(--space-2));
}
.title {
  margin: 0;
  font-size: var(--text-lg);
  font-weight: 600;
}
/* The kind is a choice within the form, not a place: buttons, not tabs. */
.kinds {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-1);
  margin: 0 calc(-1 * var(--space-2));
}
.kinds button {
  padding: var(--space-1) var(--space-3);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  font: inherit;
  cursor: pointer;
}
.kinds button:hover {
  color: var(--fg);
}
.kinds button.on {
  background: var(--hover);
  color: var(--fg);
  font-weight: 500;
}
.note {
  color: var(--muted);
  font-size: var(--text-sm);
}
.split-note,
.rate {
  align-self: center;
  padding-top: var(--space-4);
}
.rate {
  grid-column: span 2;
}
.extras {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-1);
  font-size: var(--text-sm);
}
.sep {
  width: 1px;
  height: 16px;
  margin: 0 var(--space-2);
  background: var(--rule);
}
.link {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  padding: 2px var(--space-2);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  font: inherit;
  cursor: pointer;
}
.link:hover {
  color: var(--fg);
  background: var(--hover);
}
.split-toggle {
  margin-left: auto;
}
.muted {
  color: var(--muted);
}
.foot-actions {
  display: flex;
  gap: var(--space-2);
}
.foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  font-size: var(--text-sm);
}
/* Narrow screens: one field under another. */
@media (max-width: 640px) {
  .foot .muted {
    display: none;
  }
}
</style>
