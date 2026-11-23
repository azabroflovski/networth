import type { Transaction, TransactionDebt } from "@/lib/api/types";
import { isZero, sumDecimals } from "@/lib/money";
import { SYSTEM_ACCOUNT_TYPES } from "@/transactions/rows";

// The person's balance is plus when they owe me, so money given to them adds.
//
// What a move about to be made will be, from the balance now (the server
// says what recorded ones were). Money goes two ways, given ("to") or got
// ("from"); what that means comes from the balance before it: giving when they owe nothing is lending, when I
// owe them it is paying back; getting is borrowing or being paid back.
export type Action = "lend" | "repay" | "borrow" | "get_back";

export function actionOf(direction: "to" | "from", balanceBefore: string): Action {
  const owed = !isZero(balanceBefore);
  const iOwe = owed && balanceBefore.startsWith("-");
  const owesMe = owed && !iOwe;
  if (direction === "to") return iOwe ? "repay" : "lend";
  return owesMe ? "get_back" : "borrow";
}

// What an operation did to the debt and the balance after it come from the
// server (`debts` of a transaction), read over the person's whole history.
export type Kind = TransactionDebt["action"];

export type Step = {
  tx: Transaction;
  kind: Kind;
  currency: string;
  amount: string; // change of the person's balance
  mine: string | null; // my account the money came from or went to
  after: string; // the person's balance after it, in this currency
};

const OWN_EXCLUDED = new Set(["person", ...SYSTEM_ACCOUNT_TYPES]);

// One step per operation and currency with the person, in the given order.
export function steps(txs: Transaction[], personId: string): Step[] {
  return txs.flatMap((tx) =>
    tx.debts
      .filter((debt) => debt.person_id === personId)
      .map((debt) => ({
        tx,
        kind: debt.action,
        currency: debt.currency,
        amount: debt.amount,
        mine: tx.entries.find((e) => !OWN_EXCLUDED.has(e.account_type))?.account_name ?? null,
        after: debt.balance_after,
      })),
  );
}

// What the debt in a currency is made of since it was last settled: the
// money that made it (given to them when they owe me, taken from them when
// I owe them), the money back and how many moves that took. Steps come
// newest first, as the history shows them.
export type Story = { made: string | null; back: string | null; moves: number };

export function storyOf(all: Step[], currency: string): Story {
  const chronological = all.filter((s) => s.currency === currency).toReversed();
  const settled = chronological.findLastIndex((s) => isZero(s.after));
  const since = chronological.slice(settled + 1);
  const last = since.at(-1);
  if (!last) return { made: null, back: null, moves: 0 };
  const owesMe = !last.after.startsWith("-");
  const madeIt = (s: Step) => !isZero(s.amount) && s.amount.startsWith("-") !== owesMe;
  const total = (moves: Step[]) =>
    moves.length ? sumDecimals(moves.map((s) => s.amount)).replace("-", "") : null;
  return {
    made: total(since.filter(madeIt)),
    back: total(since.filter((s) => !isZero(s.amount) && !madeIt(s))),
    moves: since.length,
  };
}
