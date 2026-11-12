import { expect, test } from "bun:test";
import type { Entry, Transaction } from "@/api/types";
import { toRow } from "./rows";

const entry = (
  account_id: string,
  account_type: string,
  amount: string,
  category_id: string | null = null,
  currency = "UZS",
): Entry => ({ account_id, account_name: account_id, account_type, currency, amount, category_id });

const tx = (type: Transaction["type"], entries: Entry[]): Transaction => ({
  id: "t1",
  type,
  occurred_on: "2026-11-12",
  description: null,
  tag_ids: [],
  reverses_id: null,
  reversed_by_id: null,
  replaces_id: null,
  idempotency_key: null,
  created_by: "u1",
  inserted_at: "2026-11-12T10:00:00Z",
  entries,
  exchange: null,
});

test("split expense: one amount, a line per category", () => {
  const row = toRow(
    tx("expense", [
      entry("exp", "expense", "200000.00", "food"),
      entry("exp", "expense", "100000.00", "household"),
      entry("Card", "card", "-300000.00"),
    ]),
  );
  expect(row.money).toEqual({ amount: "-300000.00", currency: "UZS" });
  expect(row.tone).toBe("expense");
  expect(row.categoryIds).toEqual(["food", "household"]);
  expect(row.lines.map((l) => l.money.amount)).toEqual(["-200000.00", "-100000.00"]);
});

test("exchange with fee shows what arrived and what left, fee included", () => {
  const row = toRow(
    tx("exchange", [
      entry("xusd", "exchange", "100.00", null, "USD"),
      entry("Cash USD", "cash", "-100.00", null, "USD"),
      entry("exp", "expense", "1.50", "bank", "USD"),
      entry("Cash USD", "cash", "-1.50", null, "USD"),
      entry("Card", "card", "1270000.00"),
      entry("xuzs", "exchange", "-1270000.00"),
    ]),
  );
  expect(row.accounts).toEqual(["Cash USD", "Card"]);
  expect(row.money).toEqual({ amount: "1270000.00", currency: "UZS" });
  expect(row.secondary).toEqual({ amount: "-101.50", currency: "USD" });
  expect(row.signed).toBe(false);
});

test("account view shows the change of that account, debts growing negative", () => {
  const payment = tx("expense", [
    entry("exp", "expense", "50000.00", "food"),
    entry("Credit", "credit_card", "-50000.00"),
  ]);
  expect(toRow(payment, "Credit").money.amount).toBe("-50000.00");

  const transfer = tx("transfer", [
    entry("Card", "card", "500000.00"),
    entry("Cash", "cash", "-500000.00"),
  ]);
  const row = toRow(transfer, "Cash");
  expect(row.money.amount).toBe("-500000.00");
  expect(row.accounts).toEqual(["Card"]);
});

test("income is signed, correction is marked", () => {
  const income = {
    ...tx("income", [
      entry("Card", "card", "15000000.00"),
      entry("inc", "income", "-15000000.00", "salary"),
    ]),
    replaces_id: "t0",
  };
  const row = toRow(income);
  expect(row.tone).toBe("income");
  expect(row.signed).toBe(true);
  expect(row.corrected).toBe(true);
  expect(row.lines).toEqual([]);
});
