import type { Transaction } from "@/lib/api/types";
import { negate, sumDecimals, toDecimal, toMinor } from "@/lib/money";
import { type Money, type Row, toRow } from "./rows";

// A row of the list as shown: the operation, how it reads, the account's
// balance after it (on an account's page), and where its day (or currency,
// sorted by amount) begins and ends.
export type ListRow = {
  tx: Transaction;
  row: Row;
  balanceAfter: string | null;
  firstOfDay: boolean;
  lastOfDay: boolean;
};

// Newest first, unless the server sorted them by amount: then grouped by
// currency as given. `balance` is the account's today; each row's balance
// after it is found backwards from it, in the account's `exponent`.
export function listRows(
  transactions: Transaction[],
  options: { accountId?: string; balance?: string; byAmount?: boolean; exponent?: number },
): ListRow[] {
  const { accountId, byAmount, exponent } = options;
  const visible = byAmount
    ? transactions
    : transactions.toSorted(
        (a, b) =>
          b.occurred_on.localeCompare(a.occurred_on) || b.inserted_at.localeCompare(a.inserted_at),
      );
  const rows = visible.map((tx) => toRow(tx, accountId));
  const group = (i: number) => (byAmount ? rows[i]?.money.currency : visible[i]?.occurred_on);
  let after =
    options.balance && accountId && !byAmount && exponent !== undefined ? options.balance : null;
  return visible.map((tx, i) => {
    const row = rows[i]!;
    const balanceAfter = after;
    if (after !== null && exponent !== undefined) {
      after = toDecimal(toMinor(after, exponent) - toMinor(row.money.amount, exponent), exponent);
    }
    return {
      tx,
      row,
      balanceAfter,
      firstOfDay: group(i - 1) !== group(i),
      lastOfDay: group(i + 1) !== group(i),
    };
  });
}

// Spending of each day in every currency, for its heading. A day of a single
// expense is not summed: its row already shows the amount. An exchange's fee
// is spent, as the report counts it.
export function spentByDay(rows: Row[]): Map<string, Money[]> {
  const days = new Map<string, Map<string, string[]>>();
  const add = (date: string, money: Money) => {
    const day = days.get(date) ?? new Map<string, string[]>();
    day.set(money.currency, [...(day.get(money.currency) ?? []), money.amount]);
    days.set(date, day);
  };
  for (const row of rows) {
    if (row.tone === "expense") add(row.date, row.money);
    if (row.fee) add(row.date, { ...row.fee, amount: negate(row.fee.amount) });
  }
  const sums = new Map<string, Money[]>();
  for (const [date, day] of days) {
    if ([...day.values()].flat().length < 2) continue;
    sums.set(
      date,
      [...day].map(([currency, amounts]) => ({ currency, amount: sumDecimals(amounts) })),
    );
  }
  return sums;
}

// Diagonal arrows: money left me or came to me; straight: it moved between
// my own accounts. An opening balance came from before tracking.
export function otherArrow(row: Row): "out" | "in" | "move" | null {
  const other = row.other;
  if (other.kind === "account" || other.kind === "person") return other.arrow;
  return other.kind === "before_tracking" ? "in" : null;
}
