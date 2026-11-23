import { refresh } from "./load";
import { ws } from "./path";
import { markFresh } from "./store";
import { fetchPage, type Page, type Range } from "./transactionList";
import { rememberAccounts } from "@/accounts/recent";
import { ApiError, api, query } from "@/lib/api/client";
import type { Suggestion, Transaction, TransactionTotals } from "@/lib/api/types";

export type Line = { amount: string; category_id: string | null };

export type PostInput = { occurred_on?: string; description: string | null; tag_ids?: string[] } & (
  | { type: "expense" | "income"; account_id: string; lines: Line[] }
  | { type: "transfer"; from_account_id: string; to_account_id: string; amount: string }
  | {
      type: "exchange";
      from_account_id: string;
      to_account_id: string;
      from_amount: string;
      to_amount: string;
    }
);

// The latest operations with `q` in their description or category name.
export async function findTransactions(q: string, limit: number) {
  const page = await api<Page>("GET", `${ws()}/transactions${query({ q, limit })}`);
  return page.transactions;
}

// Everything the filters find, summed by the server (`range` without paging).
export async function transactionTotals(range: Range) {
  const { totals } = await api<{ totals: TransactionTotals }>(
    "GET",
    `${ws()}/transactions/totals${query({ ...range, sort: undefined })}`,
  );
  return totals;
}

// The latest operations, newest first.
export async function recentTransactions(limit: number) {
  return (await fetchPage({}, limit)).transactions;
}

// What an expense or income with this description likely is, and the
// accounts it is likely paid from, learnt from the history by the server.
export async function suggestEntry(params: {
  description: string;
  type?: "expense" | "income";
  category_id?: string;
}) {
  const { suggestion } = await api<{ suggestion: Suggestion }>(
    "GET",
    `${ws()}/transactions/suggestion${query(params)}`,
  );
  return suggestion;
}

// Whether anything was ever spent here (the first step of a new workspace).
export async function hasSpent() {
  const page = await fetchPage({ type: "expense" }, 1);
  return page.transactions.length > 0;
}

const sourceOf = (input: PostInput) =>
  "account_id" in input ? input.account_id : input.from_account_id;

export async function post(input: PostInput): Promise<Transaction> {
  rememberAccounts([sourceOf(input)]);
  const { transaction } = await api<{ transaction: Transaction }>("POST", `${ws()}/transactions`, {
    ...input,
    idempotency_key: crypto.randomUUID(),
  });
  await refresh();
  markFresh([transaction.id]);
  return transaction;
}

// All or none: the server validates every item first and answers with the
// errors of all of them, keyed transactions.<index>.<field>. Keys are made
// when an item is queued, so sending the queue again posts nothing twice.
export async function postMany(
  inputs: (PostInput & { idempotency_key: string })[],
): Promise<Transaction[]> {
  rememberAccounts([...new Set(inputs.map(sourceOf).toReversed())]);
  const { transactions: posted } = await api<{ transactions: Transaction[] }>(
    "POST",
    `${ws()}/transactions/batch`,
    { transactions: inputs },
  );
  await refresh();
  markFresh(posted.map((tx) => tx.id));
  return posted;
}

// An opening balance changes only its amount, in the account's natural sign.
export type Changes = (Partial<PostInput> | { type: "opening_balance"; amount: string }) & {
  occurred_on?: string;
  description?: string | null;
  tag_ids?: string[];
};

// Edits name the version they change; a concurrent edit answers 409 stale.
export async function update(tx: Transaction, changes: Changes): Promise<Transaction> {
  const { transaction } = await reloadOnStale(
    api<{ transaction: Transaction }>("PATCH", `${ws()}/transactions/${tx.id}`, {
      ...changes,
      version: tx.version,
    }),
  );
  await refresh();
  markFresh([transaction.id]);
  return transaction;
}

export async function remove(tx: Transaction) {
  await reloadOnStale(api("DELETE", `${ws()}/transactions/${tx.id}`, { version: tx.version }));
  await refresh();
}

// Someone changed the operation meanwhile: show the current data, keep the error.
async function reloadOnStale<T>(request: Promise<T>): Promise<T> {
  try {
    return await request;
  } catch (error) {
    if (error instanceof ApiError && (error.code === "stale" || error.code === "not_found")) {
      await refresh();
    }
    throw error;
  }
}

export async function getTransaction(id: string) {
  const { transaction } = await api<{ transaction: Transaction }>(
    "GET",
    `${ws()}/transactions/${id}`,
  );
  return transaction;
}

// Everything done with a person, all time, newest first.
export async function personHistory(personId: string): Promise<Transaction[]> {
  const all: Transaction[] = [];
  let cursor: string | undefined;
  do {
    const page = await api<{ transactions: Transaction[]; next_cursor: string | null }>(
      "GET",
      `${ws()}/transactions${query({ person_id: personId, limit: 200, cursor })}`,
    );
    all.push(...page.transactions);
    cursor = page.next_cursor ?? undefined;
  } while (cursor);
  return all;
}
