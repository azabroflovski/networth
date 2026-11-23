import { negate } from "@/lib/money";

// A debt there is already, as its form gives it: who (a person's id, or
// "new:<name>" for one not added yet), which way, how much.
export type Way = "owes_me" | "i_owe";
export type DebtValues = { person: string; way: Way; amount: string; currency: string };

export const newPersonName = (person: string) =>
  person.startsWith("new:") ? person.slice(4) : null;

// The person's account opens with it: plus when they owe me.
export const signedDebt = (d: { way: Way; amount: string }) =>
  d.way === "owes_me" ? d.amount : negate(d.amount);
