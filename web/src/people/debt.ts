import type { Account, Person } from "@/lib/api/types";
import { isZero, negate } from "@/lib/money";

// A debt there is already, as its form gives it: who (a person's id, or
// "new:<name>" for one not added yet), which way, how much.
export type Way = "owes_me" | "i_owe";
export type DebtValues = { person: string; way: Way; amount: string; currency: string };

export const newPersonName = (person: string) =>
  person.startsWith("new:") ? person.slice(4) : null;

// The person's account opens with it: plus when they owe me.
export const signedDebt = (d: { way: Way; amount: string }) =>
  d.way === "owes_me" ? d.amount : negate(d.amount);

// A balance with a person read as words: plus, they owe me; minus, I owe
// them; and the amount said without its sign.
export type State = "owes_me" | "i_owe" | "settled";
export const stateOf = (balance: string): State =>
  balance.startsWith("-") ? "i_owe" : !isZero(balance) ? "owes_me" : "settled";
export const plain = (amount: string) => amount.replace(/^-/, "");

// Each person with something owed now, with their accounts that hold it
// (one per currency).
export function owing(people: Person[], accounts: Account[]) {
  const open = accounts.filter((a) => !a.archived_at && a.person_id && !isZero(a.balance));
  return people
    .map((person) => ({ person, accounts: open.filter((a) => a.person_id === person.id) }))
    .filter((row) => row.accounts.length);
}
