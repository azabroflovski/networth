import { ws } from "./path";
import { store } from "./store";
import { api, query } from "@/lib/api/client";
import type { Transaction } from "@/lib/api/types";
import { shiftDays } from "@/lib/dates";

// The operations list the pages show, a page of the history at a time.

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

let latestLoad = 0;

const PAGE = 100;

export type Page = { transactions: Transaction[]; next_cursor: string | null };

export const fetchPage = (range: Range, limit: number, cursor?: string) =>
  api<Page>("GET", `${ws()}/transactions${query({ ...range, limit, cursor })}`);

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

// The latest operation, before a date if given: an empty month points to it.
export async function latest({ before, accountId }: { before?: string; accountId?: string }) {
  const to = before && shiftDays(before, -1);
  const page = await fetchPage({ to, account_id: accountId }, 1);
  return page.transactions[0] ?? null;
}
