import type { DuePayment } from "@/lib/api/types";
import { store } from "@/workspace/store";
import { localDate } from "@/lib/dates";

// Payments whose day has come (today or earlier), oldest first.
export const dueNow = (): DuePayment[] =>
  store.due
    .filter((d) => d.due_on <= localDate())
    .toSorted((a, b) => a.due_on.localeCompare(b.due_on));

// One per recurring payment: its oldest date, the only one that can be paid.
export function payableNow(): DuePayment[] {
  const seen = new Set<string>();
  return dueNow().filter((d) => !seen.has(d.recurring.id) && !!seen.add(d.recurring.id));
}

// Those that move money on an account, from it or into it.
export const payableOn = (accountId: string) =>
  payableNow().filter(
    (d) => d.recurring.account_id === accountId || d.recurring.to_account_id === accountId,
  );
