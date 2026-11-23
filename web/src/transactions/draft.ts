import type { Transaction } from "@/lib/api/types";
import type { PostInput } from "@/workspace/transactions";
import { formOf, sides } from "./rows";

// "person" names a person rather than an account: the person's account in
// the currency of the operation is found or opened when it is saved. "to"
// moves money to the person, "from" brings it from them; whether that is a
// loan or a repayment the balance tells, not the user.
export type Target =
  | { kind: "category"; id: string | null; type: "expense" | "income" }
  | { kind: "account"; id: string }
  | { kind: "person"; personId: string; direction: "to" | "from" };

// A split receipt: the first line is target + amount, the rest are `lines`.
export type Line = { categoryId: string | null; amount: string | null };

export type Draft = {
  description: string;
  accountId: string | null;
  target: Target;
  amount: string | null;
  toAmount: string | null;
  lines: Line[];
};

export const emptyDraft = (accountId: string | null): Draft => ({
  description: "",
  accountId,
  target: { kind: "category", id: null, type: "expense" },
  amount: null,
  toAmount: null,
  lines: [],
});

const abs = (amount: string) => amount.replace("-", "");

// personOf tells whose account it is, for the person accounts of a transfer:
// such a transfer is edited the way it was entered, as "gave" or "got".
export function draftOf(
  tx: Transaction,
  personOf: (accountId: string) => string | null = () => null,
): Draft | null {
  const user = sides(tx.entries);
  const form = formOf(tx);
  const description = tx.description ?? "";
  const categorized = tx.entries.filter(
    (e) => e.account_type === "expense" || e.account_type === "income",
  );

  if ((form === "expense" || form === "income") && categorized.length <= 1 && user.length === 1) {
    const [own] = user as [(typeof user)[number]];
    return {
      description,
      accountId: own.accountId,
      target: { kind: "category", id: categorized[0]?.category_id ?? null, type: form },
      amount: abs(own.money.amount),
      toAmount: null,
      lines: [],
    };
  }

  const from = user.find((side) => side.money.amount.startsWith("-"));
  const to = user.find((side) => !side.money.amount.startsWith("-"));
  if (form === "transfer" && from && to) {
    const toPerson = personOf(to.accountId);
    const fromPerson = personOf(from.accountId);
    if (toPerson || fromPerson) {
      return {
        description,
        accountId: toPerson ? from.accountId : to.accountId,
        target: toPerson
          ? { kind: "person", personId: toPerson, direction: "to" }
          : { kind: "person", personId: fromPerson!, direction: "from" },
        amount: to.money.amount,
        toAmount: null,
        lines: [],
      };
    }
    return {
      description,
      accountId: from.accountId,
      target: { kind: "account", id: to.accountId },
      amount: to.money.amount,
      toAmount: null,
      lines: [],
    };
  }
  if (form === "exchange" && from && to && categorized.length === 0) {
    return {
      description,
      accountId: from.accountId,
      target: { kind: "account", id: to.accountId },
      amount: abs(from.money.amount),
      toAmount: to.money.amount,
      lines: [],
    };
  }
  return null;
}

/** The draft with the person's account in place of the "person" target. */
export function withPersonAccount(draft: Draft, personAccountId: string): Draft {
  if (draft.target.kind !== "person" || !draft.accountId) return draft;
  return draft.target.direction === "to"
    ? { ...draft, target: { kind: "account", id: personAccountId } }
    : { ...draft, accountId: personAccountId, target: { kind: "account", id: draft.accountId } };
}

export function inputOf(
  draft: Draft,
  currencyOf: (accountId: string) => string | undefined,
  extra: { tag_ids?: string[]; occurred_on?: string } = {},
): PostInput | null {
  const { accountId, amount, target } = draft;
  if (!accountId || !amount) return null;
  const description = draft.description.trim() || null;

  if (target.kind === "person") return null;

  if (target.kind === "account") {
    if (target.id === accountId) return null;
    if (currencyOf(target.id) === currencyOf(accountId)) {
      return {
        type: "transfer",
        from_account_id: accountId,
        to_account_id: target.id,
        amount,
        description,
        ...extra,
      };
    }
    if (!draft.toAmount) return null;
    return {
      type: "exchange",
      from_account_id: accountId,
      to_account_id: target.id,
      from_amount: amount,
      to_amount: draft.toAmount,
      description,
      ...extra,
    };
  }

  const rest = draft.lines ?? [];
  if (rest.some((line) => !line.amount)) return null;
  return {
    type: target.type,
    account_id: accountId,
    lines: [
      { amount, category_id: target.id },
      ...rest.map((line) => ({ amount: line.amount ?? "", category_id: line.categoryId })),
    ],
    description,
    ...extra,
  };
}
