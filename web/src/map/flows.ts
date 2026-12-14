import type { Account, Category, Transaction } from "@/lib/api/types";
import { sumDecimals } from "@/lib/money";

// Where money went in a period, as a map: income by its categories, one's
// own accounts, people, expense by its categories; a flow from one to
// another per currency. Each entry that gives (a credit) feeds those that
// take (debits); an exchange goes from one account straight to the other.
// Opening balances and corrections are not movements: left out.

export type Column = "income" | "accounts" | "expense" | "people";

export type MapNode = {
  id: string;
  column: Column;
  name: string;
  to: { name: string; params: { id: string } } | null;
  account?: Account;
};

export type Flow = { from: string; to: string; currency: string; amount: string };

type Book = {
  accounts: Account[];
  categories: Category[];
  noCategory: string;
  personName: (id: string) => string;
};

export function moneyMap(transactions: Transaction[], book: Book) {
  const nodes = new Map<string, MapNode>();
  const sums = new Map<string, Flow & { parts: string[] }>();
  const byId = new Map(book.accounts.map((a) => [a.id, a]));
  const categories = new Map(book.categories.map((c) => [c.id, c]));
  const top = (id: string | null | undefined) => {
    let c = id ? categories.get(id) : undefined;
    while (c?.parent_id) c = categories.get(c.parent_id) ?? c;
    return c;
  };

  function node(entry: Transaction["entries"][number]): string | null {
    const type = entry.account_type;
    if (type === "expense" || type === "income") {
      const c = top(entry.category_id);
      const id = `${type}:${c?.id ?? "none"}`;
      if (!nodes.has(id))
        nodes.set(id, {
          id,
          column: type,
          name: c?.name ?? book.noCategory,
          to: c ? { name: "category", params: { id: c.id } } : null,
        });
      return id;
    }
    const account = byId.get(entry.account_id);
    if (type === "person") {
      const pid = account?.person_id;
      if (!pid) return null;
      const id = `person:${pid}`;
      if (!nodes.has(id))
        nodes.set(id, {
          id,
          column: "people",
          name: book.personName(pid),
          to: { name: "person", params: { id: pid } },
        });
      return id;
    }
    if (type === "exchange" || type === "opening_balance" || type === "adjustment") return null;
    const id = `account:${entry.account_id}`;
    if (!nodes.has(id))
      nodes.set(id, {
        id,
        column: "accounts",
        name: entry.account_name,
        to: { name: "account", params: { id: entry.account_id } },
        account,
      });
    return id;
  }

  function add(from: string | null, to: string | null, currency: string, amount: string) {
    if (!from || !to || from === to) return;
    const key = `${from}>${to}>${currency}`;
    const known = sums.get(key);
    if (known) known.parts.push(amount);
    else sums.set(key, { from, to, currency, amount, parts: [amount] });
  }

  for (const tx of transactions) {
    if (tx.type === "opening_balance" || tx.type === "adjustment") continue;
    const x = tx.exchange;
    if (x) {
      const entry = (id: string) => tx.entries.find((e) => e.account_id === id);
      const from = entry(x.from_account_id);
      const to = entry(x.to_account_id);
      if (from && to) add(node(from), node(to), x.from_currency, x.from_amount);
      continue;
    }
    const gives = tx.entries.filter((e) => e.amount.startsWith("-"));
    const takes = tx.entries.filter((e) => !e.amount.startsWith("-") && Number(e.amount) !== 0);
    if (gives.length === 1) {
      const from = node(gives[0]!);
      for (const e of takes) add(from, node(e), e.currency, e.amount);
    } else if (takes.length === 1) {
      const to = node(takes[0]!);
      for (const e of gives) add(node(e), to, e.currency, e.amount.slice(1));
    }
  }

  const flows: Flow[] = [...sums.values()].map(({ parts, ...f }) => ({
    ...f,
    amount: sumDecimals(parts),
  }));
  const used = new Set(flows.flatMap((f) => [f.from, f.to]));
  return { nodes: [...nodes.values()].filter((n) => used.has(n.id)), flows };
}
