import { createCategory } from "@/workspace/categories";
import { createPerson, personAccount } from "@/workspace/people";
import { createTag } from "@/workspace/tags";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import { actionOf } from "@/people/history";
import type { Option } from "@/ui/UiCombobox.vue";
import { type Draft, type Target, withPersonAccount } from "./draft";
import { isOwn } from "@/accounts/own";
import { accountLabel } from "./options";

// The "category or to" choice of an operation, shared by the entry form and
// the cells of the table.

export const accountById = (id: string | null) => store.accounts.find((a) => a.id === id);
export const currencyOf = (id: string) => accountById(id)?.currency;

// Combobox values: "cat:<id>" for a category, "acc:<id>" for an account to move money to.
export function targetValue(target: Target): string | null {
  if (target.kind === "account") return `acc:${target.id}`;
  if (target.kind === "person") return `person:${target.direction}:p:${target.personId}`;
  return target.id ? `cat:${target.id}` : null;
}

const PERSON = /^person:(to|from):(p|n):(.+)$/;

function parseTarget(value: string | null, previous: Target): Target {
  if (value?.startsWith("acc:")) return { kind: "account", id: value.slice(4) };
  const person = PERSON.exec(value ?? "");
  if (person?.[2] === "p") {
    return { kind: "person", direction: person[1] as "to" | "from", personId: person[3] ?? "" };
  }
  if (value?.startsWith("cat:")) {
    const id = value.slice(4);
    const kind = store.categories.find((c) => c.id === id)?.kind ?? "expense";
    return { kind: "category", id, type: kind };
  }
  return {
    kind: "category",
    id: null,
    type: previous.kind === "category" ? previous.type : "expense",
  };
}

// What the "category or to" choice means for the draft. "new:<kind>:<name>"
// creates a category; "person:<direction>:n:<name>" creates a person.
export async function resolveTarget(
  value: string | null,
  draft: { accountId: string | null; target: Target },
): Promise<{ accountId: string | null; target: Target }> {
  const category = /^new:(expense|income):(.+)$/.exec(value ?? "");
  if (category) {
    const kind = category[1] as "expense" | "income";
    const created = await createCategory(category[2] ?? "", kind);
    return { accountId: draft.accountId, target: { kind: "category", id: created.id, type: kind } };
  }

  // A new person is created now; their account waits for the save.
  const newPerson = PERSON.exec(value ?? "");
  if (newPerson?.[2] === "n") {
    const person = await createPerson(newPerson[3] ?? "");
    return {
      accountId: draft.accountId,
      target: {
        kind: "person",
        direction: newPerson[1] as "to" | "from",
        personId: person.id,
      },
    };
  }

  return { accountId: draft.accountId, target: parseTarget(value, draft.target) };
}

// A "person" target becomes the person's account in the operation's currency.
export async function materialize(draft: Draft): Promise<Draft> {
  const currency = draft.accountId ? currencyOf(draft.accountId) : undefined;
  if (draft.target.kind !== "person" || !currency) return draft;
  const account = await personAccount(draft.target.personId, currency);
  return withPersonAccount(draft, account.id);
}

function categoryTargets(kind: "expense" | "income", group: string): Option[] {
  const active = store.categories.filter((c) => c.kind === kind && !c.archived_at);
  return active
    .filter((c) => c.parent_id === null)
    .flatMap((parent) => [
      { value: `cat:${parent.id}`, label: parent.name, group },
      ...active
        .filter((c) => c.parent_id === parent.id)
        .map((c) => ({ value: `cat:${c.id}`, label: `${parent.name} · ${c.name}`, group })),
    ]);
}

const hasAccount = (personId: string) =>
  store.accounts.some((a) => a.person_id === personId && !a.archived_at);

// With a person money goes two ways: given to them or got from them. Whether
// it is a loan or a repayment their balance shows, so the user does not pick.
// Without a search only people with a balance are offered; the account in
// the operation's currency is found or opened on save.
const directions = ["to", "from"] as const;

// The words follow who owes whom now, in the currency of the operation's
// account: "lend" when nobody owes, "pay back" when I owe them, and so on.
// What money given or got will be, from the balance with the person now, or
// from `before` when an operation is edited (its own effect left out).
export function debtAction(
  personId: string | null,
  direction: "to" | "from",
  currency?: string,
  before?: string,
) {
  const balance = store.accounts.find(
    (a) => a.person_id === personId && a.currency === currency && !a.archived_at,
  )?.balance;
  return actionOf(direction, before ?? balance ?? "0");
}

const personLabel = (personId: string | null, direction: "to" | "from", currency?: string) =>
  `debt.${debtAction(personId, direction, currency)}` as const;

function personOptions(search: string, selected: string | null, currency?: string): Option[] {
  const term = search.toLowerCase();
  const group = t("target.group.debt");
  const people = store.people.filter((person) =>
    term ? person.name.toLowerCase().includes(term) : hasAccount(person.id),
  );
  const options: Option[] = people.flatMap((person) =>
    directions.map((direction) => ({
      value: `person:${direction}:p:${person.id}`,
      label: t(personLabel(person.id, direction, currency), { name: person.name }),
      group,
    })),
  );

  // A new person only when the search finds nobody: "Бо" means Бобур.
  if (search && people.length === 0) {
    for (const direction of directions)
      options.push({
        value: `person:${direction}:n:${search}`,
        label: `+ ${t(personLabel(null, direction), { name: search })}`,
        group,
      });
  }

  // The chosen action stays visible even when the search hides it.
  if (selected?.startsWith("person:") && !options.some((o) => o.value === selected)) {
    const target = parseTarget(selected, { kind: "category", id: null, type: "expense" });
    if (target.kind === "person") {
      const person = store.people.find((p) => p.id === target.personId);
      if (person)
        options.push({
          value: selected,
          label: t(personLabel(person.id, target.direction, currency), { name: person.name }),
          group,
        });
    }
  }
  return options;
}

export function targetOptions(
  sourceId: string | null,
  sameCurrencyOnly: boolean,
  search = "",
  selected: string | null = null,
): Option[] {
  const source = accountById(sourceId);
  const available = store.accounts
    .filter((a) => !a.archived_at && a.id !== sourceId)
    .filter((a) => !sameCurrencyOnly || !source || a.currency === source.currency);
  const own = available.filter(isOwn).map((a) => ({
    value: `acc:${a.id}`,
    label: accountLabel(a),
    group: t("target.group.transfer"),
    // A transfer to another currency is an exchange: a second amount follows.
    hint:
      source && a.currency !== source.currency
        ? `${t("target.exchange")} · ${a.currency}`
        : a.currency,
    chip: `→ ${a.name}`,
  }));
  // Person accounts are offered through their people (personOptions).
  const people = personOptions(search.trim(), selected, source?.currency);

  const name = search.trim();
  const exists = (kind: "expense" | "income") =>
    store.categories.some((c) => c.kind === kind && c.name.toLowerCase() === name.toLowerCase());
  const create = name
    ? (["expense", "income"] as const)
        .filter((kind) => !exists(kind))
        .map((kind) => ({
          value: `new:${kind}:${name}`,
          label: t(`target.new_${kind}`, { name }),
          group: t("target.create"),
        }))
    : [];

  return [
    ...categoryTargets("expense", t("target.group.expense")),
    ...categoryTargets("income", t("target.group.income")),
    ...own,
    ...people,
    ...create,
  ];
}

export async function newTag(name: string): Promise<string> {
  return (await createTag(name)).id;
}
