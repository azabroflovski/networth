import { expect, test } from "bun:test";
import type { Entry, Transaction } from "@/lib/api/types";
import { draftOf, emptyDraft, inputOf, withPersonAccount } from "./draft";

const entry = (
  account_id: string,
  account_type: string,
  amount: string,
  category_id: string | null = null,
  currency = "UZS",
): Entry => ({
  account_id,
  account_name: account_id,
  account_type,
  currency,
  amount,
  category_id,
});
const tx = (type: Transaction["type"], entries: Entry[]): Transaction => ({
  id: "t1",
  type,
  occurred_on: "2026-11-12",
  description: "Корзинка",
  tag_ids: [],
  version: 1,
  idempotency_key: null,
  created_by: "u1",
  inserted_at: "2026-11-12T10:00:00Z",
  entries,
  exchange: null,
});
const currencies: Record<string, string> = {
  card: "UZS",
  cash: "UZS",
  usd: "USD",
  "sasha-usd": "USD",
  "mom-usd": "USD",
};
const currencyOf = (id: string) => currencies[id];

test("an expense round-trips through a draft", () => {
  const draft = draftOf(
    tx("expense", [
      entry("exp", "expense", "184500.00", "food"),
      entry("card", "card", "-184500.00"),
    ]),
  );
  expect(draft).toEqual({
    description: "Корзинка",
    accountId: "card",
    target: { kind: "category", id: "food", type: "expense" },
    amount: "184500.00",
    toAmount: null,
    lines: [],
  });
  expect(inputOf(draft!, currencyOf)).toEqual({
    type: "expense",
    account_id: "card",
    lines: [{ amount: "184500.00", category_id: "food" }],
    description: "Корзинка",
  });
});

test("the target decides the type: account in the same currency is a transfer", () => {
  const draft = {
    ...emptyDraft("cash"),
    amount: "500000",
    target: { kind: "account", id: "card" } as const,
  };
  expect(inputOf(draft, currencyOf)?.type).toBe("transfer");
});

test("an account in another currency is an exchange and needs the received amount", () => {
  const draft = {
    ...emptyDraft("usd"),
    amount: "100",
    target: { kind: "account", id: "card" } as const,
  };
  expect(inputOf(draft, currencyOf)).toBeNull();
  expect(inputOf({ ...draft, toAmount: "1270000" }, currencyOf)).toMatchObject({
    type: "exchange",
    from_amount: "100",
    to_amount: "1270000",
  });
});

test("an income category makes an income; no category stays an expense", () => {
  const income = {
    ...emptyDraft("card"),
    amount: "15000000",
    target: { kind: "category", id: "salary", type: "income" } as const,
  };
  expect(inputOf(income, currencyOf)?.type).toBe("income");
  expect(inputOf({ ...emptyDraft("card"), amount: "10" }, currencyOf)?.type).toBe("expense");
});

test("a split or a transfer to itself is not editable cell by cell", () => {
  const split = tx("expense", [
    entry("exp", "expense", "200000.00", "food"),
    entry("exp", "expense", "100000.00", "household"),
    entry("card", "card", "-300000.00"),
  ]);
  expect(draftOf(split)).toBeNull();
  expect(
    inputOf(
      { ...emptyDraft("card"), amount: "1", target: { kind: "account", id: "card" } },
      currencyOf,
    ),
  ).toBeNull();
});

test("a person target becomes a transfer to or from the person's account", () => {
  const gave = {
    ...emptyDraft("usd"),
    amount: "300",
    target: { kind: "person", personId: "sasha", direction: "to" } as const,
  };
  expect(inputOf(gave, currencyOf)).toBeNull();
  expect(inputOf(withPersonAccount(gave, "sasha-usd"), currencyOf)).toMatchObject({
    type: "transfer",
    from_account_id: "usd",
    to_account_id: "sasha-usd",
  });

  const got = { ...gave, target: { ...gave.target, direction: "from" } as const };
  expect(inputOf(withPersonAccount(got, "sasha-usd"), currencyOf)).toMatchObject({
    type: "transfer",
    from_account_id: "sasha-usd",
    to_account_id: "usd",
  });
});

test("extra lines make a split; every line needs an amount", () => {
  const draft = {
    ...emptyDraft("card"),
    amount: "200000",
    target: { kind: "category", id: "food", type: "expense" } as const,
    lines: [{ categoryId: "household", amount: "100000" }],
  };
  expect(inputOf(draft, currencyOf)).toMatchObject({
    type: "expense",
    account_id: "card",
    lines: [
      { amount: "200000", category_id: "food" },
      { amount: "100000", category_id: "household" },
    ],
  });
  expect(inputOf({ ...draft, lines: [{ categoryId: null, amount: null }] }, currencyOf)).toBeNull();
});

const personOf = (id: string) => (id === "bobur-usd" ? "bobur" : null);

test("a transfer with a person is edited as gave or got, with my account kept", () => {
  const got = draftOf(
    tx("transfer", [entry("usd", "cash", "100.00"), entry("bobur-usd", "person", "-100.00")]),
    personOf,
  );
  expect(got).toMatchObject({
    accountId: "usd",
    target: { kind: "person", personId: "bobur", direction: "from" },
    amount: "100.00",
  });

  const gave = draftOf(
    tx("transfer", [entry("bobur-usd", "person", "40.00"), entry("usd", "cash", "-40.00")]),
    personOf,
  );
  expect(gave).toMatchObject({
    accountId: "usd",
    target: { kind: "person", personId: "bobur", direction: "to" },
  });
});
