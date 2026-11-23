import { refresh } from "./load";
import { ws } from "./path";
import { markFresh, store } from "./store";
import { api, query } from "@/lib/api/client";
import type { Account, AccountActivity, AccountRemoval, Transaction } from "@/lib/api/types";

export async function accountActivity(id: string, from: string, to: string) {
  const { activity } = await api<{ activity: AccountActivity }>(
    "GET",
    `${ws()}/accounts/${id}/activity${query({ from, to })}`,
  );
  return activity;
}

// The balance as of today; the difference is posted as a correction, or as
// an expense or income in `category_id`.
export async function setBalance(
  accountId: string,
  input: { balance: string; note?: string; category_id?: string },
) {
  const { balance_change } = await api<{ balance_change: { transaction: Transaction | null } }>(
    "POST",
    `${ws()}/accounts/${accountId}/balance`,
    input,
  );
  await refresh();
  if (balance_change.transaction) markFresh([balance_change.transaction.id]);
}

export async function updateAccount(id: string, changes: { name?: string; archived?: boolean }) {
  const { account } = await api<{ account: Account }>("PATCH", `${ws()}/accounts/${id}`, changes);
  store.accounts = store.accounts.map((a) => (a.id === id ? account : a));
}

// What deleting the account would do; with `toAccountId`, moving its
// operations there.
export async function accountRemoval(id: string, toAccountId?: string) {
  const { removal } = await api<{ removal: AccountRemoval }>(
    "GET",
    `${ws()}/accounts/${id}/removal${query({ to_account_id: toAccountId })}`,
  );
  return removal;
}

// An empty account goes as is; one with history by a choice: its operations
// moved to another account, or deleted with it (confirmed by its name).
export type RemovalChoice =
  | { transactions: "move"; to_account_id: string }
  | { transactions: "delete"; confirm: string };

export async function deleteAccount(id: string, choice?: RemovalChoice) {
  await api("DELETE", `${ws()}/accounts/${id}`, choice);
  await refresh();
}

export async function createAccount(input: {
  name?: string;
  type: Account["type"];
  currency: string;
  opening_balance?: string;
  person_id?: string;
  description?: string;
}): Promise<Account> {
  const { account } = await api<{ account: Account }>("POST", `${ws()}/accounts`, {
    ...input,
    idempotency_key: crypto.randomUUID(),
  });
  await refresh();
  return account;
}

export async function balancesOn(on: string) {
  const { report } = await api<{ report: { on: string; accounts: Account[] } }>(
    "GET",
    `${ws()}/reports/balances${query({ on })}`,
  );
  return report.accounts;
}
