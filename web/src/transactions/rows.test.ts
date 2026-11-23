import { expect, test } from "bun:test";
import type { Entry, Transaction } from "@/lib/api/types";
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
  version: 1,
  idempotency_key: null,
  created_by: "u1",
  inserted_at: "2026-11-12T10:00:00Z",
  entries,
  exchange: null,
  debts: [],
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
  const row = toRow({
    ...tx("exchange", [
      entry("xusd", "exchange", "100.00", null, "USD"),
      entry("Cash USD", "cash", "-100.00", null, "USD"),
      entry("exp", "expense", "1.50", "bank", "USD"),
      entry("Cash USD", "cash", "-1.50", null, "USD"),
      entry("Card", "card", "1270000.00"),
      entry("xuzs", "exchange", "-1270000.00"),
    ]),
    exchange: {
      from_amount: "100.00",
      from_currency: "USD",
      to_amount: "1270000.00",
      to_currency: "UZS",
      fee_amount: "1.50",
    } as Transaction["exchange"],
  });
  expect(row.kind).toBe("exchange");
  expect(row.account).toBe("Cash USD");
  expect(row.other).toEqual({ kind: "account", name: "Card", arrow: "move" });
  expect(row.money).toEqual({ amount: "1270000.00", currency: "UZS" });
  expect(row.secondary).toEqual({ amount: "-101.50", currency: "USD" });
  expect(row.fee).toEqual({ amount: "1.50", currency: "USD" });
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
  const out = toRow(transfer, "Cash");
  expect(out.money.amount).toBe("-500000.00");
  expect(out.other).toEqual({ kind: "account", name: "Card", arrow: "out" });

  const into = toRow(transfer, "Card");
  expect(into.money.amount).toBe("500000.00");
  expect(into.other).toEqual({ kind: "account", name: "Cash", arrow: "in" });
});

test("income is signed", () => {
  const income = {
    ...tx("income", [
      entry("Card", "card", "15000000.00"),
      entry("inc", "income", "-15000000.00", "salary"),
    ]),
  };
  const row = toRow(income);
  expect(row.tone).toBe("income");
  expect(row.signed).toBe(true);
  expect(row.lines).toEqual([]);
});

test("money with a person shows my account and the person, out or in", () => {
  const gave = toRow(
    tx("debt", [entry("Bobur", "person", "100.00"), entry("Cash", "cash", "-100.00")]),
  );
  expect(gave.kind).toBe("gave");
  expect(gave.account).toBe("Cash");
  expect(gave.other).toEqual({ kind: "person", name: "Bobur", arrow: "out" });
  expect(gave.money.amount).toBe("-100.00");

  const got = toRow(
    tx("debt", [entry("Cash", "cash", "100.00"), entry("Bobur", "person", "-100.00")]),
  );
  expect(got.kind).toBe("got");
  expect(got.account).toBe("Cash");
  expect(got.other).toEqual({ kind: "person", name: "Bobur", arrow: "in" });
  expect(got.money.amount).toBe("100.00");
});

test("a forgiven debt moves only the person's account: no account of mine", () => {
  const writtenOff = toRow(
    tx("debt", [entry("exp", "expense", "500.00"), entry("Bobur", "person", "-500.00")]),
  );
  expect(writtenOff.kind).toBe("written_off");
  expect(writtenOff.account).toBeNull();
  expect(writtenOff.other).toEqual({ kind: "person", name: "Bobur", arrow: null });
  expect(writtenOff.money.amount).toBe("-500.00");

  const forgiven = toRow(
    tx("debt", [entry("inc", "income", "-500.00"), entry("Bobur", "person", "500.00")]),
  );
  expect(forgiven.kind).toBe("forgiven_me");
  expect(forgiven.account).toBeNull();
});

test("a debt there already names the person and who owes, unsigned", () => {
  const row = toRow(
    tx("opening_balance", [
      entry("Sasha", "person", "2000000.00"),
      entry("ob", "opening_balance", "-2000000.00"),
    ]),
  );
  expect(row.kind).toBe("opening_debt");
  expect(row.other).toEqual({ kind: "person", name: "Sasha", arrow: null, owesMe: true });
  expect(row.account).toBeNull();
  expect(row.money.amount).toBe("2000000.00");
  expect(row.signed).toBe(false);

  const owed = toRow(
    tx("opening_balance", [
      entry("Brother", "person", "-80.00"),
      entry("ob", "opening_balance", "80.00"),
    ]),
  );
  expect(owed.other).toEqual({ kind: "person", name: "Brother", arrow: null, owesMe: false });
  expect(owed.money.amount).toBe("80.00");
});

test("an opening balance came from before tracking; a reconciliation is a difference", () => {
  const opening = toRow(
    tx("opening_balance", [
      entry("Card", "card", "100.00"),
      entry("ob", "opening_balance", "-100.00"),
    ]),
  );
  expect(opening.kind).toBe("opening_balance");
  expect(opening.other).toEqual({ kind: "before_tracking" });
  expect(opening.account).toBe("Card");
  expect(opening.signed).toBe(false);

  const adjustment = toRow(
    tx("adjustment", [entry("Card", "card", "-15.00"), entry("adj", "adjustment", "15.00")]),
  );
  expect(adjustment.kind).toBe("adjustment");
  expect(adjustment.other).toEqual({ kind: "difference" });
  expect(adjustment.account).toBe("Card");
  expect(adjustment.signed).toBe(true);
});

test("an expense or income says its categories and the account", () => {
  const row = toRow(
    tx("expense", [
      entry("exp", "expense", "45000.00", "food"),
      entry("Card", "card", "-45000.00"),
    ]),
  );
  expect(row.kind).toBe("expense");
  expect(row.other).toEqual({ kind: "categories" });
  expect(row.account).toBe("Card");
  expect(row.categoryIds).toEqual(["food"]);
});

test("money given or got says loan or repayment as the server read it", () => {
  const repaid = toRow({
    ...tx("debt", [entry("Bobur", "person", "100.00"), entry("Cash", "cash", "-100.00")]),
    debts: [
      {
        person_id: "p1",
        person_name: "Bobur",
        account_id: "Bobur",
        currency: "UZS",
        action: "repay",
        amount: "100.00",
        balance_after: "-20.00",
      },
    ],
  });
  expect(repaid.kind).toBe("gave");
  expect(repaid.debtAction).toBe("repay");
});
