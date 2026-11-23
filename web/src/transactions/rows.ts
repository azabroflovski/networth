import type { Entry, Transaction } from "@/lib/api/types";
import { isZero, negate, sumDecimals } from "@/lib/money";

export const SYSTEM_ACCOUNT_TYPES = new Set([
  "expense",
  "income",
  "opening_balance",
  "exchange",
  "adjustment",
]);
export const LIABILITY_TYPES = new Set(["credit_card", "loan"]);

export type Money = { amount: string; currency: string };

// What an operation is, as a row says it: the form it was entered in, with
// money given to or got from a person, a forgiven debt and a debt there
// already told apart.
export type Kind =
  | "expense"
  | "income"
  | "transfer"
  | "exchange"
  | "gave"
  | "got"
  | "written_off"
  | "forgiven_me"
  | "opening_balance"
  | "opening_debt"
  | "adjustment";

// The second column: what the money was for, or who or where it went to or
// came from. "out" left me (or this account), "in" came to me, "move" went
// between my own accounts.
export type Other =
  | { kind: "categories" }
  | { kind: "account"; name: string; arrow: "out" | "in" | "move" }
  | { kind: "person"; name: string; arrow: "out" | "in" | null; owesMe?: boolean }
  | { kind: "before_tracking" }
  | { kind: "difference" };

export type Row = {
  id: string;
  date: string;
  type: Form;
  kind: Kind;
  description: string | null;
  categoryIds: string[];
  tagIds: string[];
  other: Other;
  // My account the money moved in; null when none did (a person's debt).
  account: string | null;
  // Money given or got: a loan or a repayment, as the server reads it.
  debtAction?: "lend" | "repay" | "borrow" | "get_back";
  money: Money;
  secondary: Money | null;
  // What an exchange cost on top, in the currency given; null without one.
  fee: Money | null;
  tone: "expense" | "income" | "neutral";
  signed: boolean;
  lines: { categoryId: string | null; money: Money }[];
};

export type Form = Exclude<Transaction["type"], "debt">;

// The form an operation was entered in. The server stores any operation with
// a person as "debt"; its entries still say whether it was a transfer to or
// from them or a forgiveness (an expense or income on their account).
export function formOf(tx: Transaction): Form {
  if (tx.type !== "debt") return tx.type;
  const types = new Set(tx.entries.map((e) => e.account_type));
  if (types.has("exchange")) return "exchange";
  if (types.has("expense")) return "expense";
  if (types.has("income")) return "income";
  return "transfer";
}

export type Side = { accountId: string; name: string; type: string; money: Money };

export function sides(entries: Entry[]): Side[] {
  const byAccount = new Map<string, Entry[]>();
  for (const entry of entries) {
    if (SYSTEM_ACCOUNT_TYPES.has(entry.account_type)) continue;
    byAccount.set(entry.account_id, [...(byAccount.get(entry.account_id) ?? []), entry]);
  }
  return [...byAccount.values()].map((group) => {
    const [first] = group as [Entry, ...Entry[]];
    return {
      accountId: first.account_id,
      name: first.account_name,
      type: first.account_type,
      money: { amount: sumDecimals(group.map((e) => e.amount)), currency: first.currency },
    };
  });
}

const isPerson = (side: Side) => side.type === "person";
const unsigned = (money: Money): Money => ({ ...money, amount: money.amount.replace("-", "") });

export function toRow(tx: Transaction, accountId?: string): Row {
  const user = sides(tx.entries);
  const categorized = tx.entries.filter(
    (e) => e.account_type === "expense" || e.account_type === "income",
  );
  const form = formOf(tx);
  const tone: Row["tone"] =
    form === "expense" ? "expense" : form === "income" ? "income" : "neutral";
  const base = {
    id: tx.id,
    date: tx.occurred_on,
    type: form,
    description: tx.description ?? null,
    categoryIds: [...new Set(categorized.flatMap((e) => (e.category_id ? [e.category_id] : [])))],
    tagIds: tx.tag_ids ?? [],
    lines:
      categorized.length > 1
        ? categorized.map((e) => ({
            categoryId: e.category_id ?? null,
            money: { amount: negate(e.amount), currency: e.currency },
          }))
        : [],
    secondary: null as Money | null,
    fee:
      tx.exchange && !isZero(tx.exchange.fee_amount)
        ? { amount: tx.exchange.fee_amount, currency: tx.exchange.from_currency }
        : null,
    tone,
  };
  const person = user.find(isPerson);
  const mine = user.filter((side) => !isPerson(side));

  // A debt there already, a forgiven one or a reconciled one: only the
  // person's account moves, none of mine.
  if (person && mine.length === 0) {
    const kind: Kind =
      form === "opening_balance"
        ? "opening_debt"
        : form === "expense"
          ? "written_off"
          : form === "income"
            ? "forgiven_me"
            : "adjustment";
    const opening = kind === "opening_debt";
    return {
      ...base,
      kind,
      other: {
        kind: "person",
        name: person.name,
        arrow: null,
        ...(opening ? { owesMe: !person.money.amount.startsWith("-") } : {}),
      },
      account: null,
      money: opening ? unsigned(person.money) : person.money,
      signed: !opening,
    };
  }

  // Money given to a person or got from them, through an account of mine.
  if (person) {
    const own = (accountId && mine.find((side) => side.accountId === accountId)) || mine[0]!;
    const gave = person.money.amount.startsWith("-") === false;
    const action = tx.debts?.find((d) => d.account_id === person.accountId)?.action;
    return {
      ...base,
      kind: gave ? "gave" : "got",
      ...(action === "lend" || action === "repay" || action === "borrow" || action === "get_back"
        ? { debtAction: action }
        : {}),
      other: { kind: "person", name: person.name, arrow: gave ? "out" : "in" },
      account: own.name,
      money: own.money,
      signed: true,
    };
  }

  const from = user.find((side) => side.money.amount.startsWith("-"));
  const to = user.find((side) => !side.money.amount.startsWith("-"));

  if ((form === "transfer" || form === "exchange") && from && to) {
    // On an account page the other account is where the money went or came
    // from; in the list of all, it moved from one of mine to another.
    if (accountId) {
      const out = from.accountId === accountId;
      const own = out ? from : to;
      return {
        ...base,
        kind: form,
        other: { kind: "account", name: (out ? to : from).name, arrow: out ? "out" : "in" },
        account: own.name,
        money: own.money,
        signed: true,
      };
    }
    return {
      ...base,
      kind: form,
      other: { kind: "account", name: to.name, arrow: "move" },
      account: from.name,
      money: to.money,
      secondary: from.money.currency === to.money.currency ? null : from.money,
      signed: false,
    };
  }

  const [main] = user;
  const money = main?.money ?? { amount: "0", currency: "" };
  if (form === "opening_balance") {
    return {
      ...base,
      kind: "opening_balance",
      other: { kind: "before_tracking" },
      account: main?.name ?? null,
      money,
      signed: !!accountId,
    };
  }
  if (form === "adjustment") {
    return {
      ...base,
      kind: "adjustment",
      other: { kind: "difference" },
      account: main?.name ?? null,
      money,
      signed: true,
    };
  }
  return {
    ...base,
    kind: form,
    other: { kind: "categories" },
    account: main?.name ?? null,
    money,
    signed: !!accountId || tone === "income",
  };
}
