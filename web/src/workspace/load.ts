import { ws } from "./path";
import { store } from "./store";
import { latest, loadTransactions } from "./transactionList";
import { session } from "@/app/session";
import { api, query } from "@/lib/api/client";
import type {
  Account,
  Category,
  Currency,
  DuePayment,
  Member,
  NetWorthReport,
  Person,
  Recurring,
  Tag,
} from "@/lib/api/types";
import { localDate, monthRange, shiftDays } from "@/lib/dates";
import { setCurrencies } from "@/lib/money";

// Loading the workspace into the store, and again after a write: what
// any change may have moved (balances, net worth, payments due, the list).

// Currencies belong to no workspace: the welcome screen needs them before
// there is one.
export async function loadCurrencies() {
  if (store.currencies.length) return;
  store.currencies = (await api<{ currencies: Currency[] }>("GET", "/currencies")).currencies;
  setCurrencies(store.currencies);
}

export async function loadWorkspace() {
  const id = session.workspaceId;
  await loadCurrencies();
  const [accounts, categories, tags, people, members] = await Promise.all([
    api<{ accounts: Account[] }>("GET", `${ws()}/accounts`),
    api<{ categories: Category[] }>("GET", `${ws()}/categories`),
    api<{ tags: Tag[] }>("GET", `${ws()}/tags`),
    api<{ people: Person[] }>("GET", `${ws()}/people`),
    api<{ members: Member[] }>("GET", `${ws()}/members`),
  ]);
  store.accounts = accounts.accounts;
  store.categories = categories.categories;
  store.tags = tags.tags;
  store.people = people.people;
  store.members = members.members;
  store.hasTransactions = null;
  await Promise.all([loadNetWorth(), loadRecurring(), checkTransactions()]);
  store.loaded = id;
}

async function checkTransactions() {
  if (store.hasTransactions) return;
  store.hasTransactions = !!(await latest({}));
}

async function loadNetWorth() {
  const { report } = await api<{ report: NetWorthReport }>("GET", `${ws()}/reports/net-worth`);
  store.netWorth = report.currencies;
  store.netWorthTotal = report.total;
}

// Everything a change elsewhere (a job, another member) may have moved.
export async function refresh() {
  const accounts = await api<{ accounts: Account[] }>("GET", `${ws()}/accounts`);
  store.accounts = accounts.accounts;
  await Promise.all([
    loadNetWorth(),
    loadRecurring(),
    checkTransactions(),
    store.range ? loadTransactions(store.range, store.transactions.length) : null,
  ]);
}

// Recurring operations: templates, and what is due up to the end of this
// month or the coming week, whichever is later.
export async function loadRecurring() {
  const monthEnd = monthRange(localDate().slice(0, 7)).to;
  const weekAhead = shiftDays(localDate(), 7);
  const to = weekAhead > monthEnd ? weekAhead : monthEnd;
  const [list, due] = await Promise.all([
    api<{ recurring: Recurring[] }>("GET", `${ws()}/recurring`),
    api<{ due: DuePayment[] }>("GET", `${ws()}/recurring/due${query({ to })}`),
  ]);
  store.recurring = list.recurring;
  store.due = due.due;
}
