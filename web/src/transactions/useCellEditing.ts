import { nextTick, ref } from "vue";
import type { Transaction } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import { exponentOf, isZero, negate } from "@/lib/money";
import { moneyExact } from "@/lib/money/show";
import type { Option } from "@/ui/UiCombobox.vue";
import { failedToSave } from "@/app/notice";
import { store } from "@/workspace/store";
import { update } from "@/workspace/transactions";
import { type Draft, draftOf, emptyDraft, inputOf } from "./draft";
import { draftOfForm, type EntryForm as FormValues, formOfTransaction } from "./form";
import { accountOptions, categoryOptions } from "./options";
import { LIABILITY_TYPES, SYSTEM_ACCOUNT_TYPES } from "./rows";
import { accountById, currencyOf, materialize } from "./targets";

// A value is edited where it is shown: the description, a plain amount, the
// tags, and in the operation's own terms the category, the account or the
// person (never turning an expense into a transfer). What a cell cannot hold
// (a split, an exchange, another currency, the kind, the date) is the entry
// form's, opened in place of the row from ⋯ or the end of a cell's list.
export type Field = "description" | "other" | "account" | "amount";
type Choice = "other" | "account";

const personOf = (id: string) => accountById(id)?.person_id ?? null;

export const formEditable = (tx: Transaction) => formOfTransaction(tx, personOf) !== null;

// The end of a cell's list: the whole operation in the form.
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
      hint: balance && !isZero(balance) && currency ? moneyExact(balance, currency) : undefined,
    };
  });
}

export function cellOptions(tx: Transaction, field: Choice): Option[] {
  const form = cellFormOf(tx);
  if (!form) return [];
  let options: Option[];
  if (field === "account") options = sameCurrencyAccounts(form, form.toAccountId);
  else if (form.kind === "transfer") options = sameCurrencyAccounts(form, form.accountId);
  else if (form.kind === "debt") options = peopleWithDebt(currencyOf(form.accountId ?? ""));
  else options = categoryOptions(form.kind);
  return [...options, fullItem()];
}

export function cellValue(tx: Transaction, field: Choice): string | null {
  const form = cellFormOf(tx);
  if (!form) return null;
  if (field === "account") return form.accountId;
  if (form.kind === "transfer") return form.toAccountId;
  if (form.kind === "debt") return form.personId;
  return form.categoryId;
}

// An expense or income may be left without a category; a transfer's or a
// debt's other side cannot.
export function takesNoCategory(tx: Transaction) {
  const kind = cellFormOf(tx)?.kind;
  return kind === "expense" || kind === "income";
}

// An opening balance is edited by its amount only, as the account shows it:
// what is owed on a credit card, not the ledger's credit.
function openingAmount(tx: Transaction) {
  const own = tx.entries.find((e) => !SYSTEM_ACCOUNT_TYPES.has(e.account_type));
  if (!own) return null;
  return LIABILITY_TYPES.has(own.account_type) ? negate(own.amount) : own.amount;
}

// A split receipt has no one amount to change in place: the form does it.
export function editable(tx: Transaction, field: "description" | "amount") {
  if (field === "description" || tx.type === "opening_balance") return true;
  return draftOf(tx, personOf) !== null;
}

// Editing the list's cells, one cell of one row at a time, and the row given
// over to the entry form. `transactions` are the list's own.
export function useCellEditing(transactions: () => Transaction[]) {
  const editing = ref<{ id: string; field: Field } | null>(null);
  const cellDraft = ref<Draft | null>(null);
  const formEditing = ref<string | null>(null);

  const isEditing = (id: string, field: Field) =>
    editing.value?.id === id && editing.value.field === field;

  function openForm(tx: Transaction) {
    if (!formEditable(tx)) return;
    editing.value = null;
    formEditing.value = tx.id;
  }

  function cancel() {
    editing.value = null;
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

  async function pickCell(tx: Transaction, field: Choice, value: string | null) {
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

  async function commit(next?: "next" | "previous") {
    const current = editing.value;
    const draft = cellDraft.value;
    const tx = transactions().find((x) => x.id === current?.id);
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
      const target = transactions().find((x) => x.id === saved.id) ?? saved;
      if (field) await edit(target, field);
    }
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

  return {
    editing,
    cellDraft,
    formEditing,
    isEditing,
    openForm,
    edit,
    cancel,
    pickCell,
    onCellKey,
    onCellBlur,
  };
}

export type CellEditing = ReturnType<typeof useCellEditing>;
