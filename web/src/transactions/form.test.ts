import { describe, expect, test } from "bun:test";
import type { Entry, Transaction } from "@/lib/api/types";
import { inputOf } from "./draft";
import { draftOfForm, emptyForm, formOfTransaction, rateOf, remainder } from "./form";

const expense = (changes = {}) => ({
  ...emptyForm("expense", "card"),
  amount: "100.00",
  ...changes,
});

describe("draftOfForm", () => {
  test("an expense goes to its category", () => {
    expect(draftOfForm(expense({ categoryId: "food" }), 2)).toMatchObject({
      accountId: "card",
      amount: "100.00",
      target: { kind: "category", id: "food", type: "expense" },
      lines: [],
    });
  });

  test("incomplete without an amount or an account", () => {
    expect(draftOfForm(expense({ amount: null }), 2)).toBeNull();
    expect(draftOfForm(expense({ accountId: null }), 2)).toBeNull();
  });

  test("a split receipt posts its lines and must be shared out fully", () => {
    const lines = [
      { categoryId: "food", amount: "70.00" },
      { categoryId: "home", amount: "30.00" },
    ];
    expect(draftOfForm(expense({ split: true, lines }), 2)).toMatchObject({
      amount: "70.00",
      target: { kind: "category", id: "food" },
      lines: [{ categoryId: "home", amount: "30.00" }],
    });
    const short = [lines[0]!, { categoryId: "home", amount: "20.00" }];
    expect(draftOfForm(expense({ split: true, lines: short }), 2)).toBeNull();
    expect(remainder(expense({ split: true, lines: short }), 2)).toBe("10.00");
  });

  test("a transfer needs another account", () => {
    const transfer = { ...emptyForm("transfer", "card"), amount: "5.00" };
    expect(draftOfForm({ ...transfer, toAccountId: "card" }, 2)).toBeNull();
    expect(draftOfForm({ ...transfer, toAccountId: "cash", toAmount: "60000" }, 2)).toMatchObject({
      target: { kind: "account", id: "cash" },
      toAmount: "60000",
    });
  });

  test("a debt names the person and the way money went", () => {
    const debt = { ...emptyForm("debt", "card"), amount: "5.00", personId: "sasha" };
    expect(draftOfForm({ ...debt, direction: "from" }, 2)?.target).toEqual({
      kind: "person",
      personId: "sasha",
      direction: "from",
    });
  });
});

const usd = (amount: string) => ({ amount, currency: "USD", exponent: 2 });
const uzs = (amount: string) => ({ amount, currency: "UZS", exponent: 0 });

describe("rateOf", () => {
  test("reads as one of the dearer currency", () => {
    expect(rateOf(usd("100.00"), uzs("1280000"))).toEqual({
      one: "USD",
      rate: "12800",
      other: "UZS",
    });
    expect(rateOf(uzs("1280000"), usd("100.00"))).toEqual({
      one: "USD",
      rate: "12800",
      other: "UZS",
    });
  });

  test("keeps four decimals", () => {
    expect(rateOf(usd("3.00"), usd("10.00"))).toEqual({ one: "USD", rate: "3.3333", other: "USD" });
  });

  test("nothing for a zero side", () => {
    expect(rateOf(usd("0.00"), uzs("5"))).toBeNull();
  });
});

const entry = (
  account_id: string,
  account_type: string,
  amount: string,
  category_id: string | null = null,
  currency = "UZS",
): Entry => ({ account_id, account_name: account_id, account_type, currency, amount, category_id });

const tx = (
  type: Transaction["type"],
  entries: Entry[],
  exchange: Transaction["exchange"] = null,
): Transaction => ({
  id: "t1",
  type,
  occurred_on: "2026-11-12",
  description: "note",
  tag_ids: [],
  version: 1,
  idempotency_key: null,
  created_by: "u1",
  inserted_at: "2026-11-12T10:00:00Z",
  entries,
  exchange,
  debts: [],
});

const personOf = (id: string) => (id === "sasha-acc" ? "sasha" : null);
const currencyOf = (id: string) => (id === "usd" ? "USD" : "UZS");
// What the form, as filled from an operation, would post again.
const again = (t: Transaction) => {
  const form = formOfTransaction(t, personOf);
  return form && inputOf(draftOfForm(form, 2)!, currencyOf);
};

describe("formOfTransaction", () => {
  test("an expense, a split receipt and an income fill the form and post the same", () => {
    const spent = tx("expense", [
      entry("exp", "expense", "45.00", "food"),
      entry("card", "card", "-45.00"),
    ]);
    expect(formOfTransaction(spent, personOf)).toMatchObject({
      kind: "expense",
      accountId: "card",
      amount: "45.00",
      categoryId: "food",
      split: false,
      description: "note",
    });
    expect(again(spent)).toMatchObject({
      type: "expense",
      account_id: "card",
      lines: [{ amount: "45.00", category_id: "food" }],
    });

    const split = tx("expense", [
      entry("exp", "expense", "70.00", "food"),
      entry("exp", "expense", "30.00", "home"),
      entry("card", "card", "-100.00"),
    ]);
    expect(formOfTransaction(split, personOf)).toMatchObject({ split: true, amount: "100.00" });
    expect(again(split)).toMatchObject({
      lines: [
        { amount: "70.00", category_id: "food" },
        { amount: "30.00", category_id: "home" },
      ],
    });

    const income = tx("income", [
      entry("card", "card", "500.00"),
      entry("inc", "income", "-500.00", "salary"),
    ]);
    expect(again(income)).toMatchObject({
      type: "income",
      lines: [{ amount: "500.00", category_id: "salary" }],
    });
  });

  test("a transfer, a debt and an exchange without a fee fill the form", () => {
    const transfer = tx("transfer", [
      entry("cash", "cash", "200.00"),
      entry("card", "card", "-200.00"),
    ]);
    expect(again(transfer)).toEqual({
      type: "transfer",
      from_account_id: "card",
      to_account_id: "cash",
      amount: "200.00",
      description: "note",
    });

    const gave = tx("debt", [
      entry("sasha-acc", "person", "100.00"),
      entry("card", "card", "-100.00"),
    ]);
    expect(formOfTransaction(gave, personOf)).toMatchObject({
      kind: "debt",
      accountId: "card",
      personId: "sasha",
      direction: "to",
      amount: "100.00",
    });

    const exchange = tx(
      "exchange",
      [
        entry("xusd", "exchange", "10.00", null, "USD"),
        entry("usd", "cash", "10.00", null, "USD"),
        entry("card", "card", "-128000.00"),
        entry("xuzs", "exchange", "128000.00"),
      ],
      { fee_amount: "0.00" } as Transaction["exchange"],
    );
    expect(again(exchange)).toMatchObject({
      type: "exchange",
      from_account_id: "card",
      to_account_id: "usd",
      from_amount: "128000.00",
      to_amount: "10.00",
    });
  });

  test("what the form does not enter is not filled", () => {
    const opening = tx("opening_balance", [
      entry("card", "card", "100.00"),
      entry("ob", "opening_balance", "-100.00"),
    ]);
    expect(formOfTransaction(opening, personOf)).toBeNull();

    const forgiven = tx("debt", [
      entry("exp", "expense", "50.00"),
      entry("sasha-acc", "person", "-50.00"),
    ]);
    expect(formOfTransaction(forgiven, personOf)).toBeNull();

    const withFee = tx(
      "exchange",
      [entry("usd", "cash", "10.00", null, "USD"), entry("card", "card", "-130000.00")],
      { fee_amount: "2000.00" } as Transaction["exchange"],
    );
    expect(formOfTransaction(withFee, personOf)).toBeNull();
  });
});
