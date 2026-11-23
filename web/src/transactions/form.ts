import type { Transaction } from "@/lib/api/types";
import { isZero, toDecimal, toMinor } from "@/lib/money";
import { type Draft, type Line } from "./draft";
import { formOf, sides } from "./rows";

// The entry form says what an operation is by its kind; each kind has its own
// fields. `accountId` is my account: spent from, got into, sent from, or the
// one money to or from a person went through.
export type EntryKind = "expense" | "income" | "transfer" | "debt";

export type EntryForm = {
  kind: EntryKind;
  amount: string | null;
  accountId: string | null;
  categoryId: string | null;
  toAccountId: string | null;
  toAmount: string | null;
  personId: string | null;
  direction: "to" | "from";
  description: string;
  // A split receipt: `amount` is the total, the lines share it out.
  split: boolean;
  lines: Line[];
};

export const KINDS: EntryKind[] = ["expense", "income", "transfer", "debt"];

export const emptyForm = (kind: EntryKind, accountId: string | null): EntryForm => ({
  kind,
  amount: null,
  accountId,
  categoryId: null,
  toAccountId: null,
  toAmount: null,
  personId: null,
  direction: kind === "income" ? "from" : "to",
  description: "",
  split: false,
  lines: [],
});

// What of the total is not given to a line yet; null without a total.
export function remainder(form: EntryForm, exponent: number): string | null {
  if (!form.amount) return null;
  const given = form.lines.reduce(
    (sum, line) => sum + (line.amount ? toMinor(line.amount, exponent) : 0n),
    0n,
  );
  return toDecimal(toMinor(form.amount, exponent) - given, exponent);
}

// The form as a draft to post, or null while it is incomplete. A split
// receipt must be shared out to the last unit.
export function draftOfForm(form: EntryForm, exponent: number): Draft | null {
  const { amount, accountId } = form;
  if (!amount || !accountId) return null;
  const base = { description: form.description, accountId, amount, toAmount: null, lines: [] };

  switch (form.kind) {
    case "expense":
    case "income": {
      if (!form.split)
        return { ...base, target: { kind: "category", id: form.categoryId, type: form.kind } };
      const [first, ...rest] = form.lines;
      if (!first?.amount || rest.some((l) => !l.amount)) return null;
      if (!isZero(remainder(form, exponent) ?? "")) return null;
      return {
        ...base,
        amount: first.amount,
        target: { kind: "category", id: first.categoryId, type: form.kind },
        lines: rest,
      };
    }
    case "transfer":
      if (!form.toAccountId || form.toAccountId === accountId) return null;
      return {
        ...base,
        target: { kind: "account", id: form.toAccountId },
        toAmount: form.toAmount,
      };
    case "debt":
      if (!form.personId) return null;
      return {
        ...base,
        target: { kind: "person", personId: form.personId, direction: form.direction },
      };
  }
}

// The rate of an exchange the way it reads best: "1 USD = 12 800 UZS" rather
// than "1 UZS = 0.0001 USD". Four decimals at most, trailing zeros dropped.
export function rateOf(
  from: { amount: string; currency: string; exponent: number },
  to: { amount: string; currency: string; exponent: number },
): { one: string; rate: string; other: string } | null {
  const a = toMinor(from.amount, from.exponent) * 10n ** BigInt(to.exponent);
  const b = toMinor(to.amount, to.exponent) * 10n ** BigInt(from.exponent);
  if (a <= 0n || b <= 0n) return null;
  const [num, den, one, other] = b >= a ? [b, a, from, to] : [a, b, to, from];
  const scaled = (num * 10000n + den / 2n) / den;
  const rate = toDecimal(scaled, 4).replace(/\.?0+$/, "");
  return { one: one.currency, rate, other: other.currency };
}

const abs = (amount: string) => amount.replace("-", "");

// A recorded operation as the form that would enter it again, for editing;
// null for what the form does not enter: opening balances, reconciliations,
// forgiven debts and exchanges with a fee (the fee would be lost).
export function formOfTransaction(
  tx: Transaction,
  personOf: (accountId: string) => string | null,
): EntryForm | null {
  const form = formOf(tx);
  const user = sides(tx.entries);
  const person = user.find((side) => side.type === "person");
  const mine = user.filter((side) => side.type !== "person");
  const base = { ...emptyForm("expense", null), description: tx.description ?? "" };

  if (form === "expense" || form === "income") {
    const [own] = mine;
    if (!own || person || mine.length > 1) return null;
    const lines = tx.entries
      .filter((e) => e.account_type === form)
      .map((e) => ({ categoryId: e.category_id ?? null, amount: abs(e.amount) }));
    const single = lines.length === 1 ? lines[0]! : null;
    return {
      ...base,
      kind: form,
      direction: form === "income" ? "from" : "to",
      accountId: own.accountId,
      amount: abs(own.money.amount),
      categoryId: single?.categoryId ?? null,
      split: !single,
      lines: single ? [] : lines,
    };
  }

  const from = user.find((side) => side.money.amount.startsWith("-"));
  const to = user.find((side) => !side.money.amount.startsWith("-"));
  if (!from || !to) return null;

  if (form === "transfer" && person) {
    const gave = to === person;
    const own = gave ? from : to;
    return {
      ...base,
      kind: "debt",
      accountId: own.accountId,
      amount: abs(own.money.amount),
      personId: personOf(person.accountId),
      direction: gave ? "to" : "from",
    };
  }
  if (form === "transfer") {
    return {
      ...base,
      kind: "transfer",
      accountId: from.accountId,
      toAccountId: to.accountId,
      amount: to.money.amount,
    };
  }
  if (form === "exchange" && !person && isZero(tx.exchange?.fee_amount ?? "0")) {
    return {
      ...base,
      kind: "transfer",
      accountId: from.accountId,
      toAccountId: to.accountId,
      amount: abs(from.money.amount),
      toAmount: to.money.amount,
    };
  }
  return null;
}
