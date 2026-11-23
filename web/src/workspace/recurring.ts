import { loadRecurring, refresh } from "./load";
import { ws } from "./path";
import { markFresh } from "./store";

import { api } from "@/lib/api/client";
import type {
  DuePayment,
  Recurring,
  RecurringCosts,
  RecurringInput,
  Transaction,
} from "@/lib/api/types";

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

// What the recurring payments add up to, per currency and in the base one.
export async function recurringCosts() {
  return (await api<{ costs: RecurringCosts }>("GET", `${ws()}/recurring/costs`)).costs;
}
