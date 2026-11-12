// Local stand-in for the API until sign-in works: same shapes, same operations, in memory.
import { computed, reactive } from "vue";
import type { Account, Category, Entry, Tag, Transaction, Workspace } from "@/api/types";
import { localDate, shiftDays } from "@/dates";
import { negate, toDecimal, toMinor } from "@/money";

const exponents: Record<string, number> = { UZS: 2, USD: 2 };
export const exponentOf = (currency: string) => exponents[currency] ?? 2;

export const workspace: Workspace = {
  id: "ws-1",
  name: "Личное",
  timezone: "Asia/Tashkent",
  role: "owner",
  deletion_scheduled_at: null,
  inserted_at: "2026-01-01T00:00:00Z",
};

let seq = 0;
const nextId = (prefix: string) => `${prefix}-${++seq}`;

const account = (
  name: string,
  type: Account["type"],
  currency: string,
  balance: string,
): Account => ({
  id: nextId("acc"),
  name,
  type,
  kind: ["credit_card", "loan", "payable"].includes(type) ? "liability" : "asset",
  currency,
  balance,
  archived_at: null,
  inserted_at: "2026-01-01T00:00:00Z",
});

const category = (
  name: string,
  kind: Category["kind"],
  parent: Category | null = null,
): Category => ({
  id: nextId("cat"),
  parent_id: parent?.id ?? null,
  kind,
  name,
  system: false,
  archived_at: null,
  inserted_at: "2026-01-01T00:00:00Z",
});

const tag = (name: string): Tag => ({
  id: nextId("tag"),
  name,
  color: null,
  inserted_at: "2026-01-01T00:00:00Z",
});

const food = category("Еда", "expense");
const categories = [
  food,
  category("Продукты", "expense", food),
  category("Кафе", "expense", food),
  category("Транспорт", "expense"),
  category("Жильё", "expense"),
  category("Здоровье", "expense"),
  category("Развлечения", "expense"),
  category("Хозтовары", "expense"),
  category("Банк", "expense"),
  category("Зарплата", "income"),
  category("Подарки", "income"),
];
const accounts = [
  account("Карта Uzcard", "card", "UZS", "9000000.00"),
  account("Наличные", "cash", "UZS", "1800000.00"),
  account("Депозит в Капиталбанке до марта 2027", "deposit", "UZS", "35000000.00"),
  account("Наличные USD", "cash", "USD", "1349.99"),
  account("Кредитка", "credit_card", "UZS", "799500.00"),
  account("Саша", "receivable", "UZS", "500000.00"),
  account("Мама", "payable", "UZS", "2000000.00"),
];
const tags = [tag("Дом"), tag("Друзья"), tag("Работа")];

export const store = reactive({
  accounts,
  categories,
  tags,
  transactions: [] as Transaction[],
});

export type Line = { amount: string; category_id: string | null };
export type PostInput = { occurred_on?: string; description: string | null; tag_ids?: string[] } & (
  | { type: "expense" | "income"; account_id: string; lines: Line[] }
  | { type: "transfer"; from_account_id: string; to_account_id: string; amount: string }
  | {
      type: "exchange";
      from_account_id: string;
      to_account_id: string;
      from_amount: string;
      to_amount: string;
    }
);

const byId = (id: string) => {
  const found = store.accounts.find((a) => a.id === id);
  if (!found) throw new Error(`no account ${id}`);
  return found;
};

const userEntry = (acc: Account, amount: string): Entry => ({
  account_id: acc.id,
  account_name: acc.name,
  account_type: acc.type,
  currency: acc.currency,
  amount,
  category_id: null,
});

const systemEntry = (
  type: string,
  currency: string,
  amount: string,
  category_id: string | null = null,
): Entry => ({
  account_id: `sys-${type}-${currency}`,
  account_name: type,
  account_type: type,
  currency,
  amount,
  category_id,
});

function applyBalances(entries: Entry[], direction: 1n | -1n) {
  for (const entry of entries) {
    const acc = store.accounts.find((a) => a.id === entry.account_id);
    if (!acc) continue;
    const exponent = exponentOf(acc.currency);
    const change = toMinor(entry.amount, exponent) * direction;
    const natural = acc.kind === "asset" ? change : -change;
    acc.balance = toDecimal(toMinor(acc.balance, exponent) + natural, exponent);
  }
}

function entriesFor(input: PostInput): Entry[] {
  switch (input.type) {
    case "expense":
    case "income": {
      const acc = byId(input.account_id);
      const exponent = exponentOf(acc.currency);
      const total = toDecimal(
        input.lines.reduce((sum, line) => sum + toMinor(line.amount, exponent), 0n),
        exponent,
      );
      const sign = input.type === "expense" ? 1 : -1;
      const lines = input.lines.map((line) =>
        systemEntry(
          input.type,
          acc.currency,
          sign > 0 ? line.amount : negate(line.amount),
          line.category_id,
        ),
      );
      return input.type === "expense"
        ? [...lines, userEntry(acc, negate(total))]
        : [userEntry(acc, total), ...lines];
    }
    case "transfer": {
      const from = byId(input.from_account_id);
      const to = byId(input.to_account_id);
      return [userEntry(to, input.amount), userEntry(from, negate(input.amount))];
    }
    case "exchange": {
      const from = byId(input.from_account_id);
      const to = byId(input.to_account_id);
      return [
        systemEntry("exchange", from.currency, input.from_amount),
        userEntry(from, negate(input.from_amount)),
        userEntry(to, input.to_amount),
        systemEntry("exchange", to.currency, negate(input.to_amount)),
      ];
    }
  }
}

export function post(input: PostInput, replaces_id: string | null = null): Transaction {
  const entries = entriesFor(input);
  const tx: Transaction = {
    id: nextId("tx"),
    type: input.type,
    occurred_on: input.occurred_on ?? localDate(),
    description: input.description,
    tag_ids: input.tag_ids ?? [],
    reverses_id: null,
    reversed_by_id: null,
    replaces_id,
    idempotency_key: null,
    created_by: "user-1",
    inserted_at: new Date().toISOString(),
    entries,
    exchange: null,
  };
  applyBalances(entries, 1n);
  store.transactions.push(tx);
  return tx;
}

export function reverse(id: string) {
  const index = store.transactions.findIndex((t) => t.id === id);
  const [tx] = store.transactions.splice(index, 1);
  if (tx) applyBalances(tx.entries, -1n);
  return tx;
}

export function correct(id: string, input: PostInput): Transaction {
  const original = reverse(id);
  return post({ ...input, occurred_on: input.occurred_on ?? original?.occurred_on }, id);
}

export function updateDescription(id: string, description: string | null) {
  const tx = store.transactions.find((t) => t.id === id);
  if (tx) tx.description = description;
}

export const netWorth = computed(() => {
  const totals = new Map<string, { assets: bigint; liabilities: bigint }>();
  for (const acc of store.accounts) {
    const exponent = exponentOf(acc.currency);
    const total = totals.get(acc.currency) ?? { assets: 0n, liabilities: 0n };
    if (acc.kind === "asset") total.assets += toMinor(acc.balance, exponent);
    else total.liabilities += toMinor(acc.balance, exponent);
    totals.set(acc.currency, total);
  }
  return [...totals].map(([currency, { assets, liabilities }]) => {
    const exponent = exponentOf(currency);
    return {
      currency,
      assets: toDecimal(assets, exponent),
      liabilities: toDecimal(liabilities, exponent),
      net: toDecimal(assets - liabilities, exponent),
    };
  });
});

const [card, cash, , usd, credit, , mom] = accounts as [Account, ...Account[]] & Account[];
const cat = (name: string) => categories.find((c) => c.name === name)?.id ?? null;
const tagId = (name: string) => tags.find((t) => t.name === name)?.id ?? "";
const day = (n: number) => shiftDays(localDate(), -n);

function seed() {
  const spend = (
    n: number,
    acc: Account,
    amount: string,
    c: string,
    description: string,
    label?: string,
  ) =>
    post({
      type: "expense",
      occurred_on: day(n),
      account_id: acc.id,
      lines: [{ amount, category_id: cat(c) }],
      description,
      tag_ids: label ? [tagId(label)] : [],
    });

  spend(34, card!, "4500000.00", "Жильё", "Аренда за октябрь");
  spend(30, cash!, "85000.00", "Здоровье", "Аптека");
  spend(26, credit!, "412000.00", "Продукты", "Makro", "Дом");
  post({
    type: "income",
    occurred_on: day(24),
    account_id: card!.id,
    lines: [{ amount: "15000000.00", category_id: cat("Зарплата") }],
    description: "Зарплата за сентябрь",
    tag_ids: [tagId("Работа")],
  });
  spend(18, cash!, "120000.00", "Кафе", "Ужин", "Друзья");

  post({
    type: "transfer",
    occurred_on: day(5),
    from_account_id: card!.id,
    to_account_id: mom!.id,
    amount: "500000.00",
    description: "Вернул маме",
  });
  post({
    type: "income",
    occurred_on: day(2),
    account_id: card!.id,
    lines: [{ amount: "15000000.00", category_id: cat("Зарплата") }],
    description: "Зарплата за октябрь",
    tag_ids: [tagId("Работа")],
  });
  post({
    type: "exchange",
    occurred_on: day(2),
    from_account_id: usd!.id,
    to_account_id: card!.id,
    from_amount: "100.00",
    to_amount: "1270000.00",
    description: "Обмен 100 USD",
  });
  spend(2, card!, "2450.75", "Банк", "Комиссия за перевод");
  spend(2, usd!, "9.99", "Развлечения", "Подписка");
  post({
    type: "expense",
    occurred_on: day(1),
    account_id: credit!.id,
    lines: [
      { amount: "200000.00", category_id: cat("Продукты") },
      { amount: "100000.00", category_id: cat("Хозтовары") },
    ],
    description: "Makro",
  });
  post({
    type: "transfer",
    occurred_on: day(1),
    from_account_id: cash!.id,
    to_account_id: card!.id,
    amount: "500000.00",
    description: "С наличных на карту",
  });
  const coffee = spend(1, cash!, "60000.00", "Кафе", "Кофе с Олей", "Друзья");
  correct(coffee.id, {
    type: "expense",
    account_id: cash!.id,
    lines: [{ amount: "65000.00", category_id: cat("Кафе") }],
    description: "Кофе с Олей",
    tag_ids: [tagId("Друзья")],
  });
  spend(0, card!, "184500.00", "Продукты", "Корзинка", "Дом");
  spend(0, card!, "32000.00", "Транспорт", "Яндекс Go");
}

seed();
