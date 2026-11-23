import { computed, reactive } from "vue";
import type { Range } from "./transactionList";
import { session } from "@/app/session";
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
  Transaction,
} from "@/lib/api/types";

// What the app holds of the current workspace; loaded and refreshed by
// load.ts, changed by the requests next to it.
export const store = reactive({
  currencies: [] as Currency[],
  accounts: [] as Account[],
  categories: [] as Category[],
  tags: [] as Tag[],
  people: [] as Person[],
  members: [] as Member[],
  netWorth: [] as NetWorthReport["currencies"],
  // All of it in the base currency, by the workspace's rates (≈).
  netWorthTotal: null as NetWorthReport["total"] | null,
  transactions: [] as Transaction[],
  recurring: [] as Recurring[],
  due: [] as DuePayment[],
  range: null as Range | null,
  // Whether the workspace has any operation; null until known. A new one
  // hides what only sorts operations (filters, periods).
  hasTransactions: null as boolean | null,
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

export const accountsOf = (personId: string) =>
  store.accounts.filter((a) => a.person_id === personId && !a.archived_at);

// Who recorded an operation, said only where it tells something: in a
// workspace shared with others, on what they recorded.
export function authorOf(userId: string | undefined): string | null {
  if (store.members.length < 2 || !userId || userId === session.user?.id) return null;
  return store.members.find((m) => m.user_id === userId)?.name ?? null;
}
