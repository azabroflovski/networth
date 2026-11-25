import { negate, toMinor } from "@/lib/money";
import type { Account } from "@/lib/api/types";
import { LIABILITY_TYPES } from "@/transactions/rows";

type Kinded = Pick<Account, "type" | "archived_at">;

// One's own account: not the settlement with a person, which is a debt shown
// through the person.
export const isOwn = (account: Pick<Account, "type">) => account.type !== "person";

// Where one's own money is (not a debt: a person's account or a loan).
export const isMoneyAccount = (account: Pick<Account, "type">) =>
  account.type !== "person" && account.type !== "loan";

// One's own account still in use: where money is recorded and picked.
export const isOpenOwn = (account: Kinded) => isOwn(account) && !account.archived_at;

// What an account that holds money keeps after `amount` leaves it, in minor
// units (negative: not enough); null for one that does not hold money (a
// credit card owes) or an amount finer than its currency.
export function leftAfter(
  account: Pick<Account, "kind" | "balance">,
  amount: string,
  exponent: number,
): bigint | null {
  if (account.kind !== "asset") return null;
  try {
    return toMinor(account.balance, exponent) - toMinor(amount, exponent);
  } catch {
    return null;
  }
}

// A balance as a list says it: what is owed on a card or a loan without its
// ledger minus.
export const shownBalance = (a: Pick<Account, "type" | "balance">) =>
  LIABILITY_TYPES.has(a.type) ? negate(a.balance) : a.balance;
