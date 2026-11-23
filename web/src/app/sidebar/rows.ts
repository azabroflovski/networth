import { useRoute } from "vue-router";
import type { Account } from "@/lib/api/types";
import { negate } from "@/lib/money";
import { LIABILITY_TYPES } from "@/transactions/rows";

// A balance as the sidebar says it: what is owed on a card or a loan without
// its ledger minus.
export const shownBalance = (a: Account) =>
  LIABILITY_TYPES.has(a.type) ? negate(a.balance) : a.balance;

// Where a row leads, keeping the month shown; whether it is the page open.
export function useSidebarRoute() {
  const route = useRoute();
  const accountLink = (a: Account) => ({
    name: "account",
    params: { id: a.id },
    query: route.query.month ? { month: route.query.month } : {},
  });
  const isCurrent = (name: string, id?: string) =>
    route.name === name && (id === undefined || route.params.id === id);
  return { accountLink, isCurrent };
}
