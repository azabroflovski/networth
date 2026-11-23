import type { AccountValues } from "@/accounts/kinds";
import type { NewWorkspace } from "@/lib/api/types";
import type { Locale } from "@/lib/i18n";
import { localCurrency } from "@/lib/money";

// The welcome screen fills a draft: the workspace and the accounts it starts
// with (any, or none), each from the app's own form. Nothing is made until it
// is created, all at once (or not at all), so going back changes anything and
// giving up leaves nothing behind. The draft keeps its step, so a reload goes
// on there, and its key: a creation retried, after a lost answer or a reload,
// returns the workspace made the first time.

export type AccountLine = AccountValues & { key: number };

export type Draft = {
  version: 8;
  key: string;
  step: "prepare" | "accounts";
  name: string | null;
  timezone: string;
  accounts: AccountLine[];
  next: number;
};

export const newDraft = (timezone: string): Draft => ({
  version: 8,
  key: crypto.randomUUID(),
  step: "prepare",
  name: null,
  timezone,
  accounts: [],
  next: 0,
});

export const valuesOf = (line: AccountLine): AccountValues => ({
  type: line.type,
  name: line.name,
  currency: line.currency,
  opening_balance: line.opening_balance,
});

// Two accounts of one name cannot be made (`except` is the one being changed).
export const taken = (d: Draft, name: string, except?: number) =>
  d.accounts.some(
    (a) => a.key !== except && a.name.trim().toLowerCase() === name.trim().toLowerCase(),
  );

// Accounts are added at the end and changed in place; the key stays.
export function put(d: Draft, values: AccountValues, key?: number) {
  const at = d.accounts.findIndex((a) => a.key === key);
  if (at === -1) d.accounts.push({ ...values, key: d.next++ });
  else d.accounts[at] = { ...values, key: key! };
}

// The total is shown in the first account's currency, else in that of the
// clock's zone (the server takes the dollar without either).
export const request = (d: Draft, language: Locale, defaultName: string): NewWorkspace => ({
  name: d.name?.trim() || defaultName,
  timezone: d.timezone,
  language,
  accounts: d.accounts.map(valuesOf),
  base_currency: d.accounts[0]?.currency ?? localCurrency(d.timezone) ?? undefined,
  idempotency_key: d.key,
});
