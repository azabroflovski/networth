import { expect, test } from "bun:test";
import type { Account, Category } from "@/lib/api/types";
import {
  type Context,
  type Hints,
  accountChoices,
  draftFrom,
  missing,
  moves,
  amountIn,
  pickAccount,
  stepChoice,
  toInput,
  toOpen,
} from "./draft";
import { read } from "./text";

const account = (id: string, name: string, currency: string, balance: string): Account => ({
  id,
  name,
  type: id === "credit" ? "credit_card" : "card",
  kind: id === "credit" ? "liability" : "asset",
  currency,
  balance,
  inserted_at: "2026-01-01T00:00:00Z",
});
const category = (id: string, name: string, kind: Category["kind"]): Category => ({
  id,
  name,
  kind,
  system: false,
  inserted_at: "2026-01-01T00:00:00Z",
});

const ctx: Context = {
  accounts: [
    account("card", "Карта", "UZS", "1000000"),
    account("cash", "Наличные", "UZS", "100"),
    account("credit", "Кредитка", "UZS", "0"),
    account("visa", "Visa USD", "USD", "50.00"),
    account("usd", "Наличные USD", "USD", "10.00"),
  ],
  categories: [category("cafe", "Кафе", "expense"), category("salary", "Зарплата", "income")],
  today: "2026-11-16",
  exponentOf: (currency) => (currency === "UZS" ? 2 : 2),
};
const known = {
  accounts: ctx.accounts,
  people: [{ id: "sasha", name: "Саша" }],
  currencies: ["UZS", "USD"],
};
const draft = (text: string, hints: Hints | null = null, changes = {}) =>
  draftFrom(read(text, known), hints, changes, ctx);

const coffee: Hints = {
  description: "Кофе",
  kind: "expense",
  categoryId: "cafe",
  accounts: [
    { accountId: "card", reason: "description" },
    { accountId: "credit", reason: "habit" },
  ],
};

test("the history decides kind, category, account and how it is written", () => {
  const d = draft("кофе 30000", coffee);
  expect(d).toMatchObject({
    kind: "expense",
    description: "Кофе",
    amount: "30000",
    categoryId: "cafe",
    accountId: "card",
    reason: "description",
    alternative: null,
    date: "2026-11-16",
  });
  expect(toInput(d, ctx)).toEqual({
    type: "expense",
    account_id: "card",
    lines: [{ amount: "30000.00", category_id: "cafe" }],
    description: "Кофе",
    occurred_on: "2026-11-16",
  });
});

test("without history the words tell: a category's name, a word for income", () => {
  expect(draft("кафе 100")).toMatchObject({ kind: "expense", categoryId: "cafe", known: true });
  expect(draft("зп 5000000")).toMatchObject({ kind: "income", categoryId: "salary" });
  expect(draft("премия 100")).toMatchObject({ kind: "income", categoryId: null, known: true });
  expect(draft("что-то 100")).toMatchObject({ kind: "expense", known: false });
});

test("an account named in the line, or several in the suggested order", () => {
  expect(draft("кофе 300 карт", coffee)).toMatchObject({ accountId: "card", reason: "named" });
  // "нал" names both cash accounts; the other one is in another currency,
  // so it is not offered as the alternative.
  const cash = draft("кофе 300 нал", coffee);
  expect(cash).toMatchObject({ accountId: "cash", alternative: null });
  const usd = draft("обед 12 usd", {
    ...coffee,
    accounts: [{ accountId: "visa", reason: "habit" }],
  });
  expect(usd).toMatchObject({ accountId: "visa", reason: "habit" });
  expect(usd.alternative).toEqual({ accountId: "usd", reason: null });
});

test("a currency written keeps only its accounts", () => {
  expect(draft("обед 12 $", coffee).choices.map((c) => c.accountId)).toEqual(["visa", "usd"]);
});

test("an account with too little goes last; a credit card is never short", () => {
  const d = draft("кофе 500", {
    ...coffee,
    accounts: [
      { accountId: "cash", reason: "description" },
      { accountId: "credit", reason: "habit" },
    ],
  });
  expect(d.choices.map((c) => c.accountId)).toEqual(["credit", "cash"]);
  expect(d.alternative).toEqual({ accountId: "cash", reason: "description" });
});

test("what the person changed wins, and the guessed reason goes", () => {
  const d = draft("кофе 30000", coffee, {
    kind: "income",
    accountId: "cash",
    date: "2026-11-15",
  });
  expect(d).toMatchObject({
    kind: "income",
    accountId: "cash",
    categoryId: null,
    reason: null,
    alternative: null,
    date: "2026-11-15",
  });
  expect(draft("кофе 30000", coffee, { categoryId: null }).categoryId).toBeNull();
});

test("nothing is recorded while something is missing or too precise", () => {
  const noAccount = draft("кофе 300");
  expect(noAccount.accountId).toBeNull();
  expect(missing(noAccount, ctx)).toEqual(["account"]);
  expect(toInput(noAccount, ctx)).toBeNull();
  expect(missing(draft("кофе", coffee, { kind: "expense" }), ctx)).toEqual(["amount"]);
  expect(toInput(draft("кофе 1.234", coffee), ctx)).toBeNull();
});

test("a transfer: from and to named with a way, one currency", () => {
  const d = draft("с карты на нал 5000");
  expect(d).toMatchObject({ kind: "transfer", fromId: "card", toId: "cash", amount: "5000" });
  expect(toInput(d, ctx)).toEqual({
    type: "transfer",
    from_account_id: "card",
    to_account_id: "cash",
    amount: "5000.00",
    description: null,
    occurred_on: "2026-11-16",
  });
  // Only "to": from is the only other account in its currency.
  expect(draft("на visa 10")).toMatchObject({ fromId: "usd", toId: "visa" });
  const across = draft("с карты на visa 10");
  expect(missing(across, ctx)).toEqual(["same_currency"]);
  expect(toInput(across, ctx)).toBeNull();
});

test("a debt: the person's account in the currency is opened first", () => {
  const d = draft("дал Саше 100000 карта");
  expect(d).toMatchObject({
    kind: "debt",
    personId: "sasha",
    direction: "to",
    accountId: "card",
  });
  expect(toOpen(d, ctx)).toEqual({ personId: "sasha", currency: "UZS" });
  expect(toInput(d, ctx)).toBeNull();

  const theirs = {
    ...account("sasha-uzs", "Саша", "UZS", "0"),
    type: "person" as const,
    person_id: "sasha",
  };
  const withTheirs = { ...ctx, accounts: [...ctx.accounts, theirs] };
  expect(toOpen(d, withTheirs)).toBeNull();
  expect(toInput(d, withTheirs)).toMatchObject({
    type: "transfer",
    from_account_id: "card",
    to_account_id: "sasha-uzs",
    amount: "100000.00",
  });
  const back = draftFrom(read("Саша вернул 50 карта", known), null, {}, withTheirs);
  expect(toInput(back, withTheirs)).toMatchObject({
    from_account_id: "sasha-uzs",
    to_account_id: "card",
  });
});

test("a kind picked by hand wins over what the line reads as", () => {
  expect(draft("с карты на нал 5000", null, { kind: "expense" }).kind).toBe("expense");
  expect(draft("кофе 300", coffee, { kind: "transfer" }).kind).toBe("transfer");
});

test("how a draft moves money, account by account", () => {
  expect(moves(draft("кофе 30000", coffee), ctx)).toEqual([
    { accountId: "card", amount: "-30000" },
  ]);
  expect(moves(draft("с карты на нал 5000"), ctx)).toEqual([
    { accountId: "card", amount: "-5000" },
    { accountId: "cash", amount: "5000" },
  ]);
  expect(moves(draft("Саша вернул 50 карта"), ctx)).toEqual([
    { accountId: "card", amount: "50" },
    { accountId: null, personId: "sasha", amount: "-50" },
  ]);
  expect(moves(draft("кофе", coffee, { kind: "expense" }), ctx)).toEqual([]);
});

test("accounts to pick: the likeliest first, then the rest in the currency", () => {
  const ids = (d: ReturnType<typeof draft>) => accountChoices(d, ctx).map((c) => c.accountId);
  const d = draft("кофе 30000", coffee);
  expect(accountChoices(d, ctx)[0]).toEqual({ accountId: "card", reason: "description" });
  expect(ids(d)).toEqual(["card", "credit", "cash"]);
  // A suggestion in another currency is not offered under the arrows.
  const usd = draft("кофе 30000", {
    ...coffee,
    accounts: [...coffee.accounts, { accountId: "visa", reason: "habit" }],
  });
  expect(ids(usd)).toEqual(["card", "credit", "cash"]);
  const onlyOther = draft("кофе 30000", {
    ...coffee,
    accounts: [
      { accountId: "card", reason: "category" },
      { accountId: "visa", reason: "habit" },
    ],
  });
  expect(onlyOther.alternative).toBeNull();
  // The pick does not reorder the list.
  expect(ids(draft("кофе 30000", coffee, pickAccount(d, "cash")))).toEqual(ids(d));
  // A transfer picks "from" among the others in the currency of "to".
  const t = draft("на нал 5000", null, { fromId: "card" });
  expect(ids(t)).toEqual(["card", "credit"]);
  expect(pickAccount(t, "credit")).toEqual({ fromId: "credit" });
});

test("the amount as recorded, and stepping through choices", () => {
  expect(amountIn(draft("кофе 30 000", coffee), ctx)).toBe("30000.00");
  expect(amountIn(draft("кофе 1.234", coffee), ctx)).toBeNull();
  expect(stepChoice(-1, 1, 3)).toBe(0);
  expect(stepChoice(0, 1, 3)).toBe(1);
  expect(stepChoice(2, 1, 3)).toBe(0);
  expect(stepChoice(0, -1, 3)).toBe(2);
  expect(stepChoice(-1, -1, 3)).toBe(2);
});
