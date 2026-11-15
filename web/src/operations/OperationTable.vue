<script setup lang="ts">
import {
  PhArrowDownLeft,
  PhArrowRight,
  PhArrowUpRight,
  PhArrowUUpLeft,
  PhCalendarBlank,
  PhPencilSimple,
  PhRepeat,
  PhTrash,
} from "@phosphor-icons/vue";
import { computed, nextTick, onUnmounted, ref, watch } from "vue";
import type { Transaction } from "@/api/types";
import { formatDay, localDate, shiftDays } from "@/dates";
import { locale, t } from "@/i18n";
import { formatAmount, isZero, negate, sumDecimals, toDecimal, toMinor } from "@/money";
import { createRecurring, exponentOf, remove, store, update } from "@/data";
import { failedToSave, showInfo } from "@/notice";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiCombobox, { type Option } from "@/ui/UiCombobox.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import UiLoading from "@/ui/UiLoading.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiDatePicker from "@/ui/UiDatePicker.vue";
import UiTagPicker from "@/ui/UiTagPicker.vue";
import UiTextField from "@/ui/UiTextField.vue";
import { accountOptions, categoryName, categoryOptions } from "./options";
import { type Draft, draftOf, emptyDraft, inputOf } from "./draft";
import { LIABILITY_TYPES, type Row, SYSTEM_ACCOUNT_TYPES, toRow } from "./rows";
import EntryForm from "./EntryForm.vue";
import { draftOfForm, type EntryForm as FormValues, formOfTransaction } from "./form";
import { accountById, currencyOf, materialize, newTag } from "./targets";
import { usePeriod } from "@/period";

// `partial`: more pages are to come, so sums over the rows would be wrong;
// `allTime`: the rows are found by a filter, not a month; `byAmount`: the
// rows come sorted by the server, grouped by currency instead of by day.
const props = defineProps<{
  transactions: Transaction[];
  accountId?: string;
  balance?: string;
  partial?: boolean;
  allTime?: boolean;
  byAmount?: boolean;
}>();

// A value is edited where it is shown: the description, a plain amount, the
// tags, and in the operation's own terms the category, the account or the
// person (never turning an expense into a transfer). What a cell cannot hold
// (a split, an exchange, another currency, the kind, the date) is the entry
// form's, opened in place of the row from ⋯ or the end of a cell's list.
type Field = "description" | "other" | "account" | "amount";

const { set: setPeriod } = usePeriod();

const personOf = (id: string) => accountById(id)?.person_id ?? null;

// Deleted rows disappear at once; the reversal is sent only when the undo window closes.
const pendingDelete = ref<{ tx: Transaction; timer: ReturnType<typeof setTimeout> } | null>(null);

function flushDelete() {
  if (!pendingDelete.value) return;
  clearTimeout(pendingDelete.value.timer);
  const { tx } = pendingDelete.value;
  pendingDelete.value = null;
  remove(tx).catch(failedToSave);
}

function removeRow(tx: Transaction) {
  flushDelete();
  editing.value = null;
  pendingDelete.value = { tx, timer: setTimeout(flushDelete, 5000) };
}

function undoDelete() {
  if (pendingDelete.value) clearTimeout(pendingDelete.value.timer);
  pendingDelete.value = null;
}

onUnmounted(flushDelete);

const rows = computed(() => {
  const kept = props.transactions.filter((tx) => tx.id !== pendingDelete.value?.tx.id);
  const visible = props.byAmount
    ? kept
    : kept.toSorted(
        (a, b) =>
          b.occurred_on.localeCompare(a.occurred_on) || b.inserted_at.localeCompare(a.inserted_at),
      );
  let after = props.balance && props.accountId && !props.byAmount ? props.balance : null;
  const currency = accountById(props.accountId ?? null)?.currency;
  const rowsOf = visible.map((tx) => toRow(tx, props.accountId));
  const group = (i: number) =>
    props.byAmount ? rowsOf[i]?.money.currency : visible[i]?.occurred_on;
  return visible.map((tx, i) => {
    const row = rowsOf[i]!;
    const balanceAfter = after;
    if (after !== null && currency) {
      const exponent = exponentOf(currency);
      after = toDecimal(toMinor(after, exponent) - toMinor(row.money.amount, exponent), exponent);
    }
    return {
      tx,
      row,
      balanceAfter,
      firstOfDay: group(i - 1) !== group(i),
      lastOfDay: group(i + 1) !== group(i),
    };
  });
});

function dayLabel(date: string) {
  const text = formatDay(date, locale.value);
  if (date === localDate()) return t("date.today", { date: text });
  if (date === shiftDays(localDate(), -1)) return t("date.yesterday", { date: text });
  return text;
}

// Spending of a day in every currency, for its header. A single expense is
// not summed: its row already shows the amount.
function daySpent(date: string) {
  const byCurrency = new Map<string, string[]>();
  for (const { row } of rows.value) {
    if (row.date !== date || row.tone !== "expense") continue;
    byCurrency.set(row.money.currency, [
      ...(byCurrency.get(row.money.currency) ?? []),
      row.money.amount,
    ]);
  }
  return [...byCurrency]
    .filter(([, amounts]) => amounts.length > 1)
    .map(([currency, amounts]) => ({ currency, amount: sumDecimals(amounts) }));
}

const totals = computed(() => {
  const byCurrency = new Map<string, { out: string[]; in: string[] }>();
  for (const { row } of rows.value) {
    if (row.tone === "neutral") continue;
    const sums = byCurrency.get(row.money.currency) ?? { out: [], in: [] };
    (row.tone === "expense" ? sums.out : sums.in).push(row.money.amount);
    byCurrency.set(row.money.currency, sums);
  }
  return [...byCurrency].map(([currency, sums]) => ({
    currency,
    out: sumDecimals(sums.out),
    in: sumDecimals(sums.in),
  }));
});

// The first column is what the user wrote, else (quieter) what the operation
// is; the second is always the category or who or where the money went.
const categoryNames = (row: Row) => row.categoryIds.map(categoryName).filter(Boolean).join(", ");

const kindTitle: Record<Row["kind"], Parameters<typeof t>[0]> = {
  expense: "type.expense",
  income: "type.income",
  transfer: "type.transfer",
  exchange: "type.exchange",
  gave: "debt.gave",
  got: "debt.got",
  written_off: "person.step.written_off",
  forgiven_me: "person.step.forgiven_me",
  opening_balance: "type.opening_balance",
  opening_debt: "list.opening_debt",
  adjustment: "type.adjustment",
};

const title = (row: Row) =>
  row.description ?? (row.debtAction ? t(`person.step.${row.debtAction}`) : t(kindTitle[row.kind]));

function otherText(row: Row): string {
  const other = row.other;
  switch (other.kind) {
    case "categories":
      return categoryNames(row) || t("operation.no_category");
    case "account":
      return other.name;
    case "person":
      return other.owesMe === undefined
        ? other.name
        : `${other.name} · ${t(other.owesMe ? "person.after.owes_me" : "person.after.i_owe")}`;
    case "before_tracking":
      return t("list.before_tracking");
    case "difference":
      return t("list.reconcile_difference");
  }
}

// Diagonal arrows: money left me or came to me; straight: it moved between
// my own accounts. An opening balance came from before tracking.
function otherArrow(row: Row): "out" | "in" | "move" | null {
  const other = row.other;
  if (other.kind === "account" || other.kind === "person") return other.arrow;
  return other.kind === "before_tracking" ? "in" : null;
}

// "Repeat every month" turns a paid operation into a recurring one; the
// operation itself counts as the payment of its date.
const repeatable = (tx: Transaction) => ["expense", "income", "transfer"].includes(tx.type);

async function repeat(tx: Transaction) {
  const own = tx.entries.filter((e) => !SYSTEM_ACCOUNT_TYPES.has(e.account_type));
  const out = own.find((e) => e.amount.startsWith("-"));
  const into = own.find((e) => !e.amount.startsWith("-"));
  const source = tx.type === "income" ? into : out;
  if (!source) return;
  try {
    await createRecurring({
      type: tx.type as "expense" | "income" | "transfer",
      account_id: source.account_id,
      to_account_id: tx.type === "transfer" ? (into?.account_id ?? null) : null,
      category_id: tx.entries.find((e) => e.category_id)?.category_id ?? null,
      amount: source.amount.replace(/^-/, ""),
      description: tx.description ?? null,
      unit: "month",
      every: 1,
      anchor_on: tx.occurred_on,
      transaction_id: tx.id,
    });
    showInfo(t("recurring.repeat_done", { day: Number(tx.occurred_on.slice(8)) }));
  } catch (error) {
    failedToSave(error);
  }
}

const formEditing = ref<string | null>(null);
const formEditable = (tx: Transaction) => formOfTransaction(tx, personOf) !== null;

function openForm(tx: Transaction) {
  if (!formEditable(tx)) return;
  editing.value = null;
  formEditing.value = tx.id;
}

const FULL = "__form";
const fullItem = (): Option => ({ value: FULL, label: t("edit.full") });

// The operation as a form, when a cell of this kind can change it in place.
function cellFormOf(tx: Transaction): FormValues | null {
  const form = formOfTransaction(tx, personOf);
  return form && !form.split && !form.toAmount ? form : null;
}

// My accounts in the currency of the operation: moving it to another currency
// would silently read the amount in that currency.
function sameCurrencyAccounts(form: FormValues, except: string | null): Option[] {
  const currency = currencyOf(form.accountId ?? "");
  return accountOptions.value.filter((o) => o.value !== except && currencyOf(o.value) === currency);
}

function peopleWithDebt(currency: string | undefined): Option[] {
  return store.people.map((person) => {
    const balance = store.accounts.find(
      (a) => a.person_id === person.id && a.currency === currency && !a.archived_at,
    )?.balance;
    return {
      value: person.id,
      label: person.name,
      hint:
        balance && !isZero(balance) && currency
          ? `${formatAmount(balance, exponentOf(currency), locale.value, currency)} ${currency}`
          : undefined,
    };
  });
}

function cellOptions(tx: Transaction, field: "other" | "account"): Option[] {
  const form = cellFormOf(tx);
  if (!form) return [];
  let options: Option[];
  if (field === "account") options = sameCurrencyAccounts(form, form.toAccountId);
  else if (form.kind === "transfer") options = sameCurrencyAccounts(form, form.accountId);
  else if (form.kind === "debt") options = peopleWithDebt(currencyOf(form.accountId ?? ""));
  else options = categoryOptions(form.kind);
  return [...options, fullItem()];
}

function cellValue(tx: Transaction, field: "other" | "account"): string | null {
  const form = cellFormOf(tx);
  if (!form) return null;
  if (field === "account") return form.accountId;
  if (form.kind === "transfer") return form.toAccountId;
  if (form.kind === "debt") return form.personId;
  return form.categoryId;
}

// An expense or income may be left without a category; a transfer's or a
// debt's other side cannot.
const takesNoCategory = (tx: Transaction) => {
  const kind = cellFormOf(tx)?.kind;
  return kind === "expense" || kind === "income";
};

async function pickCell(tx: Transaction, field: "other" | "account", value: string | null) {
  editing.value = null;
  if (value === FULL) {
    openForm(tx);
    return;
  }
  const form = cellFormOf(tx);
  if (!form || value === cellValue(tx, field)) return;
  if (!value && !(field === "other" && takesNoCategory(tx))) return;
  if (field === "account") form.accountId = value;
  else if (form.kind === "transfer") form.toAccountId = value;
  else if (form.kind === "debt") form.personId = value;
  else form.categoryId = value;
  const draft = draftOfForm(form, exponentOf(currencyOf(form.accountId ?? "") ?? ""));
  if (!draft) return;
  const input = inputOf(await materialize(draft), currencyOf, { tag_ids: tx.tag_ids ?? [] });
  if (input) await update(tx, input).catch(failedToSave);
}

// What the form does not edit (a reconciliation, an opening balance) changes
// its date from the menu: the calendar opens by the row.
const pickingDate = ref<string | null>(null);
const pickDate = (tx: Transaction) => (pickingDate.value = tx.id);

function rowMenu(tx: Transaction): MenuItem[] {
  return [
    ...(formEditable(tx)
      ? [{ label: t("edit.open"), icon: PhPencilSimple, select: () => openForm(tx) }]
      : [{ label: t("edit.date"), icon: PhCalendarBlank, select: () => pickDate(tx) }]),
    ...(repeatable(tx)
      ? [
          { label: t("recurring.repeat"), icon: PhRepeat, select: () => repeat(tx) },
          "separator" as const,
        ]
      : []),
    { label: t("edit.delete"), icon: PhTrash, danger: true, select: () => removeRow(tx) },
  ];
}

const sameSet = (a: string[], b: string[]) =>
  a.length === b.length && a.every((id) => b.includes(id));

async function saveTags(tx: Transaction, ids: string[]) {
  if (sameSet(ids, tx.tag_ids ?? [])) return;
  await update(tx, { tag_ids: ids }).catch(failedToSave);
}

async function changeDate(tx: Transaction, date: string) {
  if (date !== tx.occurred_on) await update(tx, { occurred_on: date }).catch(failedToSave);
}

// Cell editing
const editing = ref<{ id: string; field: Field } | null>(null);
const cellDraft = ref<Draft | null>(null);
// An opening balance is edited by its amount only, as the account shows it:
// what is owed on a credit card, not the ledger's credit.
function openingAmount(tx: Transaction) {
  const own = tx.entries.find((e) => !SYSTEM_ACCOUNT_TYPES.has(e.account_type));
  if (!own) return null;
  return LIABILITY_TYPES.has(own.account_type) ? negate(own.amount) : own.amount;
}

// A split receipt has no one amount to change in place: the form does it.
function editable(tx: Transaction, field: "description" | "amount") {
  if (field === "description" || tx.type === "opening_balance") return true;
  return draftOf(tx, personOf) !== null;
}

async function edit(tx: Transaction, field: Field) {
  if (field === "other" || field === "account") {
    if (cellFormOf(tx)) editing.value = { id: tx.id, field };
    else openForm(tx);
    return;
  }
  if (!editable(tx, field)) {
    openForm(tx);
    return;
  }
  editing.value = { id: tx.id, field };
  cellDraft.value = draftOf(tx, personOf) ?? {
    ...emptyDraft(null),
    description: tx.description ?? "",
    amount: tx.type === "opening_balance" ? openingAmount(tx) : null,
  };
  await nextTick();
  const input = document.querySelector<HTMLInputElement>(".cell.editing input");
  input?.focus();
  input?.select();
}

async function commit(next?: "next" | "previous") {
  const current = editing.value;
  const draft = cellDraft.value;
  const tx = props.transactions.find((x) => x.id === current?.id);
  editing.value = null;
  if (!current || !draft || !tx) return;

  let saved: Transaction = tx;
  try {
    if (current.field === "description") {
      const description = draft.description.trim() || null;
      if (description !== (tx.description ?? null)) saved = await update(tx, { description });
    } else if (tx.type === "opening_balance") {
      if (draft.amount && draft.amount !== openingAmount(tx))
        saved = await update(tx, { type: "opening_balance", amount: draft.amount });
    } else {
      // Both sides with the person's account in place, so an untouched
      // "gave" draft compares equal to the operation.
      const original = draftOf(tx, personOf);
      const before = original && (await materialize(original));
      const ready = await materialize(draft);
      const changed = JSON.stringify(before) !== JSON.stringify(ready);
      const input = changed ? inputOf(ready, currencyOf, { tag_ids: tx.tag_ids ?? [] }) : null;
      if (input) saved = await update(tx, input);
    }
  } catch (error) {
    failedToSave(error);
    return;
  }

  if (next) {
    const list: Field[] = ["description", "amount"];
    const field = list[list.indexOf(current.field) + (next === "next" ? 1 : -1)];
    const target = props.transactions.find((x) => x.id === saved.id) ?? saved;
    if (field) await edit(target, field);
  }
}

function cancel() {
  editing.value = null;
}

function onCellKey(event: KeyboardEvent) {
  if (event.key === "Escape") {
    event.preventDefault();
    cancel();
  } else if (event.key === "Tab") {
    event.preventDefault();
    commit(event.shiftKey ? "previous" : "next");
  } else if (event.key === "Enter" && !event.defaultPrevented) {
    event.preventDefault();
    commit();
  }
}

function onCellBlur(id: string, field: Field) {
  if (isEditing(id, field)) commit();
}

const isEditing = (id: string, field: Field) =>
  editing.value?.id === id && editing.value.field === field;

const deletedTitle = computed(() => {
  const tx = props.transactions.find((x) => x.id === pendingDelete.value?.tx.id);
  return tx ? title(toRow(tx)) : "";
});

// What was just written comes into view, if the list is long.
const table = ref<HTMLElement>();
watch(
  () => store.fresh,
  async (ids) => {
    if (!ids.length) return;
    await nextTick();
    table.value?.querySelector(`[data-id="${ids[0]}"]`)?.scrollIntoView({ block: "nearest" });
  },
);
</script>

<template>
  <div ref="table" class="table" :class="{ 'with-balance': accountId }">
    <div v-if="rows.length === 0" class="empty">
      <UiLoading v-if="store.loading" />
      <slot v-else name="empty">{{ t("list.empty") }}</slot>
    </div>

    <template v-for="{ tx, row, balanceAfter, firstOfDay, lastOfDay } in rows" :key="tx.id">
      <div v-if="firstOfDay" class="day-head">
        <span v-if="byAmount">{{ row.money.currency }}</span>
        <!-- A day's heading shows that day alone. -->
        <button
          v-else
          type="button"
          class="day-link"
          v-tip="t('period.show_day')"
          @click="setPeriod({ from: row.date, to: row.date })"
        >
          {{ dayLabel(row.date) }}
        </button>
        <span v-if="!byAmount" class="day-spent">
          <span v-if="daySpent(row.date).length" class="day-spent-label">{{
            t("list.day_spent")
          }}</span>
          <UiMoney
            v-for="spent in daySpent(row.date)"
            :key="spent.currency"
            :value="spent.amount"
            :currency="spent.currency"
            :exponent="exponentOf(spent.currency)"
          />
        </span>
        <span v-if="accountId && balance && !byAmount" class="day-balance">{{
          t("list.balance")
        }}</span>
      </div>
      <EntryForm
        v-if="formEditing === tx.id"
        :transaction="tx"
        class="row-form"
        @close="formEditing = null"
      />
      <div
        v-else
        class="row"
        :class="{
          'day-last': lastOfDay,
          opening: row.type === 'opening_balance',
          fresh: store.fresh.includes(tx.id),
        }"
        :data-id="tx.id"
      >
        <!-- The date of what the form edits is in the form; of the rest, the
             calendar is opened from the menu, here by the row. -->
        <UiDatePicker
          v-if="!formEditable(tx)"
          class="row-date"
          icon
          tabindex="-1"
          :model-value="row.date"
          :open="pickingDate === tx.id"
          @update:open="(o: boolean) => (pickingDate = o ? tx.id : null)"
          @update:model-value="(date: string) => changeDate(tx, date)"
        />

        <span
          class="cell with-day"
          :class="{ editing: isEditing(tx.id, 'description') }"
          @click="edit(tx, 'description')"
        >
          <UiTextField
            v-if="isEditing(tx.id, 'description') && cellDraft"
            v-model="cellDraft.description"
            @keydown="onCellKey"
            @blur="onCellBlur(tx.id, 'description')"
          />
          <template v-else>
            <span class="text" :class="{ muted: !row.description }">{{ title(row) }}</span>
            <span v-if="byAmount" class="row-day">{{ formatDay(row.date, locale) }}</span>
          </template>
        </span>

        <span
          class="cell with-tags"
          :class="{ editing: isEditing(tx.id, 'other'), locked: !formEditable(tx) }"
          @click="edit(tx, 'other')"
        >
          <UiCombobox
            v-if="isEditing(tx.id, 'other')"
            :model-value="cellValue(tx, 'other')"
            :options="cellOptions(tx, 'other')"
            :none="takesNoCategory(tx) ? t('operation.no_category') : undefined"
            default-open
            @update:model-value="(v: string | null) => pickCell(tx, 'other', v)"
            @update:open="(o: boolean) => !o && cancel()"
            @keydown="onCellKey"
          />
          <span v-else class="text muted target">
            <PhArrowUpRight v-if="otherArrow(row) === 'out'" :size="14" />
            <PhArrowDownLeft v-else-if="otherArrow(row) === 'in'" :size="14" />
            <PhArrowRight v-else-if="otherArrow(row) === 'move'" :size="14" />
            {{ otherText(row) }}
          </span>
          <UiTagPicker
            :model-value="tx.tag_ids ?? []"
            :tags="store.tags"
            :create="newTag"
            class="row-tags"
            :class="{ empty: !(tx.tag_ids ?? []).length }"
            @click.stop
            @close="(ids: string[]) => saveTags(tx, ids)"
          />
        </span>

        <span
          v-if="!accountId"
          class="cell account-cell"
          :class="{ editing: isEditing(tx.id, 'account'), locked: !formEditable(tx) }"
          @click="edit(tx, 'account')"
        >
          <UiCombobox
            v-if="isEditing(tx.id, 'account')"
            :model-value="cellValue(tx, 'account')"
            :options="cellOptions(tx, 'account')"
            default-open
            @update:model-value="(v: string | null) => pickCell(tx, 'account', v)"
            @update:open="(o: boolean) => !o && cancel()"
            @keydown="onCellKey"
          />
          <span v-else class="text muted">{{ row.account }}</span>
        </span>

        <span
          class="cell amount-cell"
          :class="{
            editing: isEditing(tx.id, 'amount'),
            locked: !editable(tx, 'amount') && !formEditable(tx),
          }"
          @click="edit(tx, 'amount')"
        >
          <UiAmountField
            v-if="isEditing(tx.id, 'amount') && cellDraft"
            v-model="cellDraft.amount"
            :exponent="exponentOf(row.money.currency)"
            :currency="row.money.currency"
            @keydown="onCellKey"
            @blur="onCellBlur(tx.id, 'amount')"
          />
          <span v-else class="money-cell" :class="row.tone">
            <UiMoney
              :value="row.money.amount"
              :currency="row.money.currency"
              :exponent="exponentOf(row.money.currency)"
              :signed="row.signed"
              :hide-code="!!accountId"
            />
            <UiMoney
              v-if="row.secondary"
              class="secondary"
              :value="row.secondary.amount"
              :currency="row.secondary.currency"
              :exponent="exponentOf(row.secondary.currency)"
            />
          </span>
        </span>

        <span v-if="accountId" class="cell right muted balance-cell">
          <UiMoney
            v-if="balanceAfter !== null"
            :value="balanceAfter"
            :currency="row.money.currency"
            :exponent="exponentOf(row.money.currency)"
            hide-code
          />
        </span>

        <span class="cell actions">
          <UiMenu
            :items="rowMenu(tx)"
            align="end"
            trigger="dots"
            class="row-menu"
            :aria-label="t('row.actions')"
          />
        </span>

        <div v-for="(line, i) in row.lines" :key="i" class="line">
          <span>{{ categoryName(line.categoryId) ?? t("operation.no_category") }}</span>
          <UiMoney
            :value="line.money.amount"
            :currency="line.money.currency"
            :exponent="exponentOf(line.money.currency)"
            hide-code
          />
        </div>
      </div>
    </template>

    <div v-if="totals.length && !accountId && !partial" class="totals">
      <span>{{ allTime ? t("column.totals_found") : t("column.totals") }}</span>
      <span v-for="sum in totals" :key="sum.currency" class="total">
        <UiMoney
          v-if="sum.out !== '0'"
          :value="sum.out"
          :currency="sum.currency"
          :exponent="exponentOf(sum.currency)"
        />
        <UiMoney
          v-if="sum.in !== '0'"
          class="income"
          :value="sum.in"
          :currency="sum.currency"
          :exponent="exponentOf(sum.currency)"
          signed
        />
      </span>
    </div>
  </div>

  <div v-if="pendingDelete" class="toast" role="status">
    <span>{{ t("toast.deleted", { title: deletedTitle }) }}</span>
    <button type="button" @click="undoDelete"><PhArrowUUpLeft /> {{ t("toast.undo") }}</button>
  </div>
</template>

<style scoped>
.table {
  --cols: minmax(0, 1.5fr) minmax(0, 1fr) minmax(0, 1fr) 170px 28px;
}
.table.with-balance {
  --cols: minmax(0, 1.7fr) minmax(0, 1fr) 150px 150px 28px;
}
.row {
  display: grid;
  grid-template-columns: var(--cols);
  gap: 0 var(--space-2);
  align-items: center;
}
.row {
  position: relative;
  min-height: var(--row-h);
  padding: 0 var(--space-2);
  border-bottom: 1px solid var(--rule);
}
/* Days are the only headings, as in the journal: no row of column titles
   competes with them. */
.day-head {
  display: flex;
  justify-content: space-between;
  padding: var(--space-5) var(--space-2) var(--space-2);
  border-bottom: 1px solid var(--rule-strong);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 500;
}
.table > .day-head:first-child {
  padding-top: 0;
}
/* A day ends with the gap before the next heading, not with a line. */
.row.day-last {
  border-bottom: 0;
}
.day-link {
  padding: 0;
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.day-link:hover {
  color: var(--fg);
  text-decoration: underline;
}
.day-spent-label {
  font-weight: 400;
}
/* The form editing a row takes its place, with air around it. */
.row-form {
  margin: var(--space-2) 0;
}
.day-spent {
  display: flex;
  gap: var(--space-3);
}
/* On an account the heading names the balance column, above it. */
.with-balance .day-head {
  display: grid;
  grid-template-columns: var(--cols);
  gap: 0 var(--space-2);
}
.with-balance .day-head > :first-child {
  grid-column: 1 / 3;
  justify-self: start;
}
.with-balance .day-spent {
  justify-content: flex-end;
}
.day-balance {
  text-align: right;
}
/* Sorted by amount, each row says its own date. */
.row-day {
  flex: none;
  margin-left: var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
}
/* Only the anchor of the calendar: unseen, not clicked. */
.row :deep(.row-date) {
  position: absolute;
  top: 0;
  left: var(--space-2);
  width: 1px;
  height: 100%;
  opacity: 0;
  pointer-events: none;
}
/* How an account or a debt began is not an event of the month: quieter. */
.row.opening .with-day .text {
  color: var(--muted);
}
.row:hover {
  background: var(--hover);
}
/* Just written or changed: marked until the next one, or a moment. */
.row.fresh {
  background: var(--fresh);
}
.cell {
  min-width: 0;
  padding: var(--space-1) 0;
}
/* The hover frame hugs the value, not the whole column. */
.text {
  display: inline-block;
  max-width: calc(100% + 2 * var(--space-2));
  vertical-align: top;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  padding: 0 var(--space-2);
  margin: 0 calc(-1 * var(--space-2));
  border-radius: var(--radius);
  cursor: text;
}
.cell:not(.locked) .text:hover {
  box-shadow: inset 0 0 0 1px var(--rule-strong);
}
.target {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
}
.with-tags {
  display: flex;
  align-items: center;
  gap: var(--space-1);
}
.with-tags > :first-child {
  flex: 1;
  min-width: 0;
}
.with-tags > .text {
  flex: 0 1 auto;
}
.with-tags :deep(.tag-trigger) {
  flex: none;
  max-width: 50%;
}
/* No tags yet: the way to add one waits at the far edge, clear of the name. */
.with-tags :deep(.tag-trigger.empty) {
  margin-left: auto;
}
/* Tags follow the category: "Food #trip". */
.with-day {
  display: flex;
  align-items: center;
  gap: var(--space-1);
}
.with-day > .text {
  min-width: 0;
}
.row :deep(.tag-trigger.empty) {
  opacity: 0;
}
.row:hover :deep(.tag-trigger.empty),
.row :deep(.tag-trigger[data-state="open"]) {
  opacity: 1;
}
.locked .text {
  cursor: default;
}
.muted {
  color: var(--muted);
}
.date {
  font-size: var(--text-sm);
}
.right,
.amount-cell {
  text-align: right;
}
.amount-cell {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
}
.money-cell {
  display: flex;
  flex-direction: column;
  align-self: flex-end;
  align-items: flex-end;
  padding: 0 var(--space-2);
  margin: 0 calc(-1 * var(--space-2));
  border-radius: var(--radius);
  font-weight: 500;
  cursor: text;
}
.locked .money-cell {
  cursor: default;
}
.cell:not(.locked) .money-cell:hover {
  box-shadow: inset 0 0 0 1px var(--rule-strong);
}
.money-cell.income {
  color: var(--income);
}
.money-cell.neutral {
  color: var(--muted);
  font-weight: 400;
}
.secondary {
  font-size: var(--text-sm);
  font-weight: 400;
}
.actions {
  text-align: right;
}
/* The menu trigger is rendered by UiMenu, out of this component's scope. */
.row :deep(.row-menu) {
  opacity: 0;
}
.row:hover :deep(.row-menu),
.row :deep(.row-menu:focus-visible),
.row :deep(.row-menu[data-state="open"]) {
  opacity: 1;
}
.line {
  grid-column: 1 / -2;
  display: flex;
  justify-content: space-between;
  padding: 0 0 var(--space-1) var(--space-3);
  color: var(--muted);
  font-size: var(--text-sm);
}
/* Narrow: a row in two lines, what and how much above, where from below,
   smaller. */
@container (max-width: 640px) {
  .row {
    grid-template-columns: minmax(0, 1fr) auto 28px;
    grid-template-areas:
      "what amount actions"
      "other side actions";
    padding-block: var(--space-1);
  }
  .row > .with-day {
    grid-area: what;
  }
  .row > .amount-cell {
    grid-area: amount;
  }
  .row > .actions {
    grid-area: actions;
  }
  .row > .with-tags {
    grid-area: other;
  }
  .row > .account-cell,
  .row > .balance-cell {
    grid-area: side;
    text-align: right;
  }
  .row > .with-tags,
  .row > .account-cell,
  .row > .balance-cell {
    padding-top: 0;
    font-size: var(--text-sm);
  }
  .line {
    grid-column: 1 / -1;
  }
  .with-balance .day-head {
    display: flex;
  }
  .totals,
  .total {
    flex-wrap: wrap;
  }
  .day-head {
    flex-wrap: wrap;
    gap: var(--space-1) var(--space-3);
  }
}
/* No hover on a touch screen: the row's ⋯ is always there. */
@media (hover: none) {
  .row :deep(.row-menu) {
    opacity: 1;
  }
}
/* Lined up with the page title: there is no table to indent it into. */
.empty {
  margin: 0;
  color: var(--muted);
}
.totals {
  display: flex;
  align-items: flex-start;
  gap: var(--space-4);
  margin-top: var(--space-3);
  padding: var(--space-3) var(--space-2);
  border-top: 1px solid var(--rule-strong);
  color: var(--muted);
  font-size: var(--text-sm);
}
.totals > span:first-child {
  margin-right: auto;
}
.total {
  display: flex;
  gap: var(--space-3);
  font-weight: 500;
  color: var(--fg);
}
.total .income {
  color: var(--income);
}
.toast {
  position: fixed;
  bottom: var(--space-5);
  left: 50%;
  translate: -50% 0;
  display: flex;
  align-items: center;
  gap: var(--space-4);
  padding: var(--space-2) var(--space-2) var(--space-2) var(--space-4);
  border-radius: var(--radius);
  background: var(--fg);
  color: var(--bg);
}
.toast button {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  padding: var(--space-1) var(--space-3);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: inherit;
  font-weight: 600;
  cursor: pointer;
}
.toast button:hover {
  background: rgb(127 127 127 / 0.25);
}
</style>
