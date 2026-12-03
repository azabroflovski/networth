<script setup lang="ts">
import { PhX } from "@phosphor-icons/vue";
import { computed, nextTick, onMounted, ref, watch } from "vue";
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
import UiTabs from "@/ui/UiTabs.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiDatePicker from "@/ui/UiDatePicker.vue";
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
import { accountOptions } from "./options";
import SplitLines from "./SplitLines.vue";
import { accountById, currencyOf, debtAction, materialize, newTag } from "./targets";

// The form for an operation: hidden until asked for, it stays open for a
// series of entries. On an account page that account comes first. Given a
// transaction it edits it instead, in place of its row: open, filled.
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

// Field captions follow the kind: money leaves or comes into my account.
const accountCaption = computed(() => {
  if (form.value.kind === "income") return t("entry.to_account");
  if (form.value.kind === "debt") return t("entry.account");
  return t("entry.from_account");
});

// Kind tabs, also Alt+1…4 from anywhere in the form. The amount and the
// description survive a change of mind.
const kindTabs = computed(() =>
  KINDS.map((kind, i) => ({
    value: kind,
    label: t(`type.${kind}`),
    tip: `${t(`type.${kind}`)} · Alt+${i + 1}`,
  })),
);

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
    submit();
  }
}

onMounted(() => {
  if (editing) focus();
});

// `isOpen`: the page hides its own "add" button while the form is there.
defineExpose({ open: show, isOpen: open });
</script>

<template>
  <div v-if="open" ref="root" class="entry" @keydown="onKey">
    <section class="card" :class="{ 'in-place': editing }">
      <header class="kinds-line">
        <UiTabs
          pills
          class="kinds"
          :options="kindTabs"
          :model-value="form.kind"
          @update:model-value="setKind"
        />
        <UiButton
          icon
          size="sm"
          v-tip="t('entry.close')"
          :aria-label="editing ? t('edit.cancel') : t('entry.close')"
          @click="close"
        >
          <PhX />
        </UiButton>
      </header>

      <div class="lead">
        <UiAmountField
          figure
          class="amount-main"
          v-model="form.amount"
          :aria-label="form.split ? t('entry.total') : t('entry.amount')"
          :exponent="exponent"
          :currency="currency"
          :invalid="missing(form.amount)"
          placeholder="0"
        />
        <UiTextField
          v-model="form.description"
          class="description"
          :placeholder="t('entry.description_placeholder', { example: descriptionExample })"
        />
      </div>

      <div class="details">
        <div v-if="form.kind === 'debt'" class="detail">
          <span class="label">
            <UiMenu :items="debtWays" trigger="text" caret class="way">
              {{ debtCaption(form.direction) }}
            </UiMenu>
          </span>
          <UiCombobox
            v-model="person"
            v-model:search="personSearch"
            :options="personChoices(personSearch)"
            :invalid="missing(form.personId)"
            :placeholder="t('entry.person_placeholder')"
          />
        </div>
        <label v-else-if="form.kind !== 'transfer' && !form.split" class="detail">
          <span class="label">{{ t("entry.category") }}</span>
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
        </label>

        <SplitLines
          v-if="form.split"
          ref="splitLines"
          v-model="form.lines"
          class="split"
          :kind="form.kind === 'income' ? 'income' : 'expense'"
          :exponent="exponent"
          :currency="currency"
          :left="left"
          :tried="tried"
        />
        <label class="detail">
          <span class="label">{{ accountCaption }}</span>
          <UiCombobox
            v-model="form.accountId"
            :options="accountOptions"
            :invalid="missing(form.accountId)"
            :placeholder="t('entry.account')"
          />
        </label>

        <label v-if="form.kind === 'transfer'" class="detail">
          <span class="label">{{ t("entry.to_account") }}</span>
          <UiCombobox
            v-model="form.toAccountId"
            :options="toAccountChoices(form.accountId, currency)"
            :invalid="missing(form.toAccountId)"
            :placeholder="t('entry.account')"
          />
        </label>

        <label v-if="isExchange" class="detail">
          <span class="label">{{ t("entry.to_amount") }}</span>
          <span class="with-note">
            <UiAmountField
              v-model="form.toAmount"
              :exponent="toCurrency ? exponentOf(toCurrency) : 2"
              :currency="toCurrency"
              :invalid="missing(form.toAmount)"
              placeholder="0"
            />
            <span v-if="rate" class="note">{{ rate }}</span>
          </span>
        </label>

        <div class="detail">
          <span class="label">{{ t("entry.when") }}</span>
          <UiDatePicker v-model="date" class="when" />
        </div>
        <div class="detail">
          <span class="label">{{ t("entry.tags") }}</span>
          <UiTagPicker
            v-model="tags"
            :tags="store.tags"
            :create="newTag"
            :add="t('tags.add_one')"
            class="tags"
          />
        </div>
      </div>

      <footer class="foot">
        <button
          v-if="form.kind === 'expense' || form.kind === 'income'"
          type="button"
          class="link"
          @click="toggleSplit"
        >
          {{ form.split ? t("entry.unsplit") : t("entry.split") }}
        </button>
        <span class="foot-actions">
          <UiButton v-if="editing" @click="close">{{ t("edit.cancel") }}</UiButton>
          <UiButton variant="primary" :disabled="saving" @click="submit">
            {{ editing ? t("edit.save") : t("entry.submit") }}
          </UiButton>
        </span>
      </footer>
    </section>
    <p class="keys">
      {{ editing ? t("entry.hint_edit") : t("entry.hint_enter") }}
    </p>
  </div>
</template>

<style scoped>
/* A card of the feed's kind, in place of "Добавить операцию" (or of the
   row it edits): the kind first, quietly; the amount large, as a figure,
   the description under it; the details as a list's rows, a caption on the
   left and the value after it; the split and the button at the foot. The
   fields inside are bare: the card is their ground. */
.entry {
  margin-bottom: var(--space-5);
}
.card {
  --field: transparent;
  --field-hover: var(--tile-hover);
  --field-focus: var(--tile-hover);
  --ring-width: 0px;
  display: flex;
  flex-direction: column;
  border-radius: var(--radius-xl);
  background: var(--tile);
}
/* Editing, in place of its row inside the day's card: that card is its
   ground; hairlines part it from the rows around. */
.card.in-place {
  border-block: 1px solid var(--rule-soft);
  border-radius: 0;
  background: none;
}
.in-place + .keys {
  display: none;
}
.kinds-line {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-2);
  padding: var(--space-3) var(--space-3) 0;
}
.lead {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
  /* Less the fields' 1px frame: the figure starts on the text line. */
  padding: var(--space-4) var(--space-4) var(--space-3) calc(var(--space-4) - 1px);
}
.description {
  margin-left: calc(-1 * var(--space-2));
  color: var(--secondary);
}
.details {
  display: flex;
  flex-direction: column;
  border-top: 1px solid var(--rule-soft);
}
.detail {
  display: grid;
  grid-template-columns: 120px minmax(0, 1fr);
  align-items: center;
  gap: var(--space-2);
  min-height: 52px;
  padding: var(--space-1) var(--space-2) var(--space-1) var(--space-4);
  border-bottom: 1px solid var(--rule-soft);
}
.label {
  color: var(--secondary);
}
.with-note {
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.note {
  padding-left: var(--space-2);
  color: var(--muted);
  font-size: var(--text-meta);
}
.tags {
  padding-left: var(--space-1);
}
/* The date's words where the fields' values start. */
.detail > .when {
  padding-left: var(--space-2);
}
.foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  padding: var(--space-3) var(--space-3) var(--space-3) var(--space-2);
}
.link {
  padding: var(--space-1) var(--space-2);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--secondary);
  font: inherit;
  cursor: pointer;
}
.link:hover {
  background: var(--tile-hover);
  color: var(--fg);
}
.foot-actions {
  display: flex;
  gap: var(--space-2);
  margin-left: auto;
}
/* The keys, quietly under the card; on a wide screen only. */
.keys {
  margin: var(--space-2) 0 0;
  padding-left: var(--space-4);
  color: var(--muted);
  font-size: var(--text-meta);
}
@media (max-width: 640px) {
  .keys {
    display: none;
  }
  .detail {
    grid-template-columns: 96px minmax(0, 1fr);
  }
}
</style>
