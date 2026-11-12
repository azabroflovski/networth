import type { Entry, Transaction } from "@/api/types";
import { negate, sumDecimals } from "@/money";

export const SYSTEM_ACCOUNT_TYPES = new Set([
  "expense",
  "income",
  "opening_balance",
  "exchange",
  "adjustment",
]);
export const LIABILITY_TYPES = new Set(["credit_card", "loan", "payable"]);

export type Money = { amount: string; currency: string };

export type Row = {
  id: string;
  date: string;
  type: Transaction["type"];
  description: string | null;
  categoryIds: string[];
  tagIds: string[];
  accounts: string[];
  money: Money;
  secondary: Money | null;
  tone: "expense" | "income" | "neutral";
  signed: boolean;
  lines: { categoryId: string | null; money: Money }[];
  corrected: boolean;
};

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

export function toRow(tx: Transaction, accountId?: string): Row {
  const user = sides(tx.entries);
  const categorized = tx.entries.filter(
    (e) => e.account_type === "expense" || e.account_type === "income",
  );
  const tone = tx.type === "expense" ? "expense" : tx.type === "income" ? "income" : "neutral";
  const base = {
    id: tx.id,
    date: tx.occurred_on,
    type: tx.type,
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
    corrected: tx.replaces_id != null,
  };

  if (accountId) {
    const own = user.find((side) => side.accountId === accountId);
    return {
      ...base,
      accounts: user.filter((side) => side.accountId !== accountId).map((side) => side.name),
      money: own?.money ?? { amount: "0", currency: "" },
      secondary: null,
      tone,
      signed: true,
    };
  }

  const from = user.find((side) => side.money.amount.startsWith("-"));
  const to = user.find((side) => !side.money.amount.startsWith("-"));
  if ((tx.type === "transfer" || tx.type === "exchange") && from && to) {
    return {
      ...base,
      accounts: [from.name, to.name],
      money: to.money,
      secondary: from.money.currency === to.money.currency ? null : from.money,
      tone,
      signed: false,
    };
  }

  const [main] = user;
  return {
    ...base,
    accounts: user.map((side) => side.name),
    money: main?.money ?? { amount: "0", currency: "" },
    secondary: null,
    tone,
    signed: tone === "income",
  };
}
