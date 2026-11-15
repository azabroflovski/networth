import { computed, reactive } from "vue";
import { ApiError, api, query } from "@/api/client";
import type {
  Account,
  AccountRemoval,
  AccountActivity,
  ActivityEvent,
  BudgetReport,
  CategoryMonths,
  Category,
  Currency,
  IncomeExpenseReport,
  NetWorthReport,
  DuePayment,
  Person,
  Recurring,
  RecurringInput,
  Tag,
  Transaction,
  TransactionTotals,
} from "@/api/types";
import { localDate, monthRange, shiftDays } from "@/dates";
import { rememberAccounts } from "@/recentAccounts";
import { session } from "@/session";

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

// A month gives from and to; without them the list spans all time and comes
// in pages (filters and search look through the whole history).
export type Range = {
  from?: string;
  to?: string;
  account_id?: string;
  category_id?: string;
  tag_id?: string;
  type?: string;
  q?: string;
  sort?: string;
};

export const store = reactive({
  currencies: [] as Currency[],
  accounts: [] as Account[],
  categories: [] as Category[],
  tags: [] as Tag[],
  people: [] as Person[],
  netWorth: [] as NetWorthReport["currencies"],
  transactions: [] as Transaction[],
  recurring: [] as Recurring[],
  due: [] as DuePayment[],
  range: null as Range | null,
  // Whether the workspace has any operation; null until known. A new one
  // hides what only sorts operations (filters, periods).
  hasOperations: null as boolean | null,
  nextCursor: null as string | null,
  loading: false,
  // The workspace whose data above is in; null while the first load runs.
  loaded: null as string | null,
  // What was just written or changed, marked in the list for a moment.
  fresh: [] as string[],
});

let freshTimer: ReturnType<typeof setTimeout> | undefined;
export function markFresh(ids: string[], ms = 2000) {
  clearTimeout(freshTimer);
  store.fresh = ids;
  freshTimer = setTimeout(() => (store.fresh = []), ms);
}

export const transactions = computed(() => store.transactions);
export const netWorth = computed(() => store.netWorth);

export const exponentOf = (currency: string) =>
  store.currencies.find((c) => c.code === currency)?.exponent ?? 2;

const ws = () => {
  if (!session.workspaceId) throw new Error("no workspace selected");
  return `/workspaces/${session.workspaceId}`;
};

// Currencies belong to no workspace: the welcome screen needs them before
// there is one.
export async function loadCurrencies() {
  if (store.currencies.length) return;
  store.currencies = (await api<{ currencies: Currency[] }>("GET", "/currencies")).currencies;
}

export async function loadWorkspace() {
  const id = session.workspaceId;
  await loadCurrencies();
  const [accounts, categories, tags, people] = await Promise.all([
    api<{ accounts: Account[] }>("GET", `${ws()}/accounts`),
    api<{ categories: Category[] }>("GET", `${ws()}/categories`),
    api<{ tags: Tag[] }>("GET", `${ws()}/tags`),
    api<{ people: Person[] }>("GET", `${ws()}/people`),
  ]);
  store.accounts = accounts.accounts;
  store.categories = categories.categories;
  store.tags = tags.tags;
  store.people = people.people;
  store.hasOperations = null;
  await Promise.all([loadNetWorth(), loadRecurring(), checkOperations()]);
  store.loaded = id;
}

async function checkOperations() {
  if (store.hasOperations) return;
  store.hasOperations = !!(await latest({}));
}

async function loadNetWorth() {
  const { report } = await api<{ report: NetWorthReport }>("GET", `${ws()}/reports/net-worth`);
  store.netWorth = report.currencies;
}

let latestLoad = 0;
const PAGE = 100;

type Page = { transactions: Transaction[]; next_cursor: string | null };
const fetchPage = (range: Range, limit: number, cursor?: string) =>
  api<Page>("GET", `${ws()}/transactions${query({ ...range, limit, cursor })}`);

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

// Whether anything was ever spent here (the first step of a new workspace).
export async function hasSpent() {
  const page = await fetchPage({ type: "expense" }, 1);
  return page.transactions.length > 0;
}

// A month is loaded whole; all time — by pages, at least `keep` rows, so a
// refresh does not drop the pages already shown.
export async function loadTransactions(range: Range, keep = 0) {
  const load = ++latestLoad;
  const bounded = !!range.from;
  store.range = range;
  store.loading = true;
  const all: Transaction[] = [];
  let cursor: string | undefined;
  try {
    do {
      const page = await fetchPage(range, bounded ? 200 : PAGE, cursor);
      all.push(...page.transactions);
      cursor = page.next_cursor ?? undefined;
      if (!bounded && all.length >= keep) break;
    } while (cursor);
  } finally {
    if (load === latestLoad) store.loading = false;
  }
  if (load === latestLoad) {
    store.transactions = all;
    store.nextCursor = cursor ?? null;
  }
}

export async function loadMoreTransactions() {
  const { range, nextCursor } = store;
  if (!range || !nextCursor) return;
  const load = latestLoad;
  const page = await fetchPage(range, PAGE, nextCursor);
  if (load !== latestLoad) return;
  store.transactions = [...store.transactions, ...page.transactions];
  store.nextCursor = page.next_cursor;
}

// The latest operation before a date, to point an empty month to it.
// The latest operation, before a date if given.
export async function latest({ before, accountId }: { before?: string; accountId?: string }) {
  const to = before && shiftDays(before, -1);
  const page = await fetchPage({ to, account_id: accountId }, 1);
  return page.transactions[0] ?? null;
}

export async function accountActivity(id: string, from: string, to: string) {
  const { activity } = await api<{ activity: AccountActivity }>(
    "GET",
    `${ws()}/accounts/${id}/activity${query({ from, to })}`,
  );
  return activity;
}

async function refresh() {
  const accounts = await api<{ accounts: Account[] }>("GET", `${ws()}/accounts`);
  store.accounts = accounts.accounts;
  await Promise.all([
    loadNetWorth(),
    loadRecurring(),
    checkOperations(),
    store.range ? loadTransactions(store.range, store.transactions.length) : null,
  ]);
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

export async function adjust(accountId: string, balance: string) {
  await api("POST", `${ws()}/accounts/${accountId}/adjust`, { balance });
  await refresh();
}

export async function createCategory(
  name: string,
  kind: Category["kind"],
  parentId: string | null = null,
): Promise<Category> {
  const { category } = await api<{ category: Category }>("POST", `${ws()}/categories`, {
    name,
    kind,
    ...(parentId ? { parent_id: parentId } : {}),
  });
  store.categories.push(category);
  return category;
}

export async function updateCategory(id: string, changes: { name?: string; archived?: boolean }) {
  const { category } = await api<{ category: Category }>(
    "PATCH",
    `${ws()}/categories/${id}`,
    changes,
  );
  store.categories = store.categories.map((c) => (c.id === id ? category : c));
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
  | { operations: "move"; to_account_id: string }
  | { operations: "delete"; confirm: string };

export async function deleteAccount(id: string, choice?: RemovalChoice) {
  await api("DELETE", `${ws()}/accounts/${id}`, choice);
  await refresh();
}

export async function createTag(name: string): Promise<Tag> {
  const { tag } = await api<{ tag: Tag }>("POST", `${ws()}/tags`, { name });
  store.tags.push(tag);
  return tag;
}

export async function renameTag(id: string, name: string) {
  const { tag } = await api<{ tag: Tag }>("PATCH", `${ws()}/tags/${id}`, { name });
  store.tags = store.tags.map((t) => (t.id === id ? tag : t));
}

export async function deleteTag(id: string) {
  await api("DELETE", `${ws()}/tags/${id}`);
  store.tags = store.tags.filter((t) => t.id !== id);
}

export async function incomeExpense(from: string, to: string) {
  const { report } = await api<{ report: IncomeExpenseReport }>(
    "GET",
    `${ws()}/reports/income-expense${query({ from, to })}`,
  );
  return report;
}

export async function budgetReport(month: string) {
  const { report } = await api<{ report: BudgetReport }>(
    "GET",
    `${ws()}/reports/budget${query({ month })}`,
  );
  return report;
}

// A category month by month: spent (or received) per currency, the limit then.
export async function categoryMonths(id: string, months = 6) {
  const { report } = await api<{ report: CategoryMonths }>(
    "GET",
    `${ws()}/reports/categories/${id}${query({ months })}`,
  );
  return report;
}

export async function setBudget(
  categoryId: string,
  currency: string,
  amount: string,
  month: string,
) {
  await api("PUT", `${ws()}/budgets`, { category_id: categoryId, currency, amount, month });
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

// The workspace's log, newest first; with `subjectId`, what happened to one
// thing (an operation's history).
export async function activityLog(cursor?: string, subjectId?: string) {
  return api<{ events: ActivityEvent[]; next_cursor: string | null }>(
    "GET",
    `${ws()}/activity${query({ limit: 50, cursor, subject_id: subjectId })}`,
  );
}

export async function getTransaction(id: string) {
  const { transaction } = await api<{ transaction: Transaction }>(
    "GET",
    `${ws()}/transactions/${id}`,
  );
  return transaction;
}

export async function createPerson(name: string): Promise<Person> {
  const { person } = await api<{ person: Person }>("POST", `${ws()}/people`, { name });
  store.people.push(person);
  return person;
}

export async function updatePerson(
  id: string,
  changes: { name?: string; description?: string | null },
) {
  const { person } = await api<{ person: Person }>("PATCH", `${ws()}/people/${id}`, changes);
  store.people = store.people.map((p) => (p.id === id ? person : p));
  await refresh();
}

// The person's account in that currency, opened if missing: plus when they
// owe me, minus when I owe them.
export function personAccount(personId: string, currency: string) {
  return createAccount({ type: "person", currency, person_id: personId });
}

export const accountsOf = (personId: string) =>
  store.accounts.filter((a) => a.person_id === personId && !a.archived_at);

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

export async function balancesOn(on: string) {
  const { report } = await api<{ report: { on: string; accounts: Account[] } }>(
    "GET",
    `${ws()}/reports/balances${query({ on })}`,
  );
  return report.accounts;
}

// Net worth at the end of each of the last `months` months, the last on `to`.
export async function netWorthHistory(to: string, months = 12) {
  const { report } = await api<{ report: { points: NetWorthReport[] } }>(
    "GET",
    `${ws()}/reports/net-worth/history${query({ to, months })}`,
  );
  return report.points;
}

export async function netWorthOn(on: string) {
  const { report } = await api<{ report: NetWorthReport }>(
    "GET",
    `${ws()}/reports/net-worth${query({ on })}`,
  );
  return report;
}

// Recurring operations: templates, and what is due up to the end of this month.
async function loadRecurring() {
  const to = monthRange(localDate().slice(0, 7)).to;
  const [list, due] = await Promise.all([
    api<{ recurring: Recurring[] }>("GET", `${ws()}/recurring`),
    api<{ due: DuePayment[] }>("GET", `${ws()}/recurring/due${query({ to })}`),
  ]);
  store.recurring = list.recurring;
  store.due = due.due;
}

// What a new template is made of (its form's values).
export type NewRecurring = RecurringInput & { type: Recurring["type"]; account_id: string };

export async function createRecurring(
  input: NewRecurring & { transaction_id?: string },
): Promise<Recurring> {
  const { recurring } = await api<{ recurring: Recurring }>("POST", `${ws()}/recurring`, input);
  await loadRecurring();
  return recurring;
}

export async function updateRecurring(
  item: Recurring,
  changes: Partial<RecurringInput> & { paused?: boolean },
) {
  try {
    await api("PATCH", `${ws()}/recurring/${item.id}`, { ...changes, version: item.version });
  } finally {
    await loadRecurring();
  }
}

export async function deleteRecurring(item: Recurring) {
  await api("DELETE", `${ws()}/recurring/${item.id}`);
  await loadRecurring();
}

export async function payRecurring(
  due: DuePayment,
  extra: { amount?: string; occurred_on?: string } = {},
): Promise<Transaction> {
  const { transaction } = await api<{ transaction: Transaction }>(
    "POST",
    `${ws()}/recurring/${due.recurring.id}/pay`,
    { due_on: due.due_on, ...extra },
  );
  await refresh();
  markFresh([transaction.id]);
  return transaction;
}

export async function skipRecurring(due: DuePayment) {
  await api("POST", `${ws()}/recurring/${due.recurring.id}/skip`, { due_on: due.due_on });
  await loadRecurring();
}

// Takes back the skip of the latest marked date: it is due again.
export async function unskipRecurring(item: Recurring, dueOn: string) {
  try {
    await api("DELETE", `${ws()}/recurring/${item.id}/skips/${dueOn}`);
  } finally {
    await loadRecurring();
  }
}
