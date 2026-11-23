import { expect, test } from "bun:test";
import type { Entry, Transaction } from "@/lib/api/types";
import { listRows, spentByDay } from "./list";

const entry = (account_id: string, account_type: string, amount: string): Entry => ({
  account_id,
  account_name: account_id,
  account_type,
  currency: "UZS",
  amount,
  category_id: null,
});

const expense = (id: string, on: string, amount: string, at = "10:00"): Transaction => ({
  id,
  type: "expense",
  occurred_on: on,
  description: null,
  tag_ids: [],
  version: 1,
  idempotency_key: null,
  created_by: "u1",
  inserted_at: `${on}T${at}:00Z`,
  entries: [entry("exp", "expense", amount), entry("card", "card", `-${amount}`)],
  exchange: null,
  debts: [],
});

test("newest first, days marked where they begin and end", () => {
  const rows = listRows(
    [
      expense("a", "2026-11-10", "100.00"),
      expense("b", "2026-11-12", "200.00", "09:00"),
      expense("c", "2026-11-12", "300.00", "11:00"),
    ],
    {},
  );
  expect(rows.map((r) => r.tx.id)).toEqual(["c", "b", "a"]);
  expect(rows.map((r) => [r.firstOfDay, r.lastOfDay])).toEqual([
    [true, false],
    [false, true],
    [true, true],
  ]);
});

test("on an account, the balance after each row, counted back from today's", () => {
  const rows = listRows(
    [expense("a", "2026-11-10", "100.00"), expense("b", "2026-11-12", "200.00")],
    { accountId: "card", balance: "1000.00", exponent: 2 },
  );
  expect(rows.map((r) => r.balanceAfter)).toEqual(["1000.00", "1200.00"]);
});

test("a day is summed only with more than one expense", () => {
  const rows = listRows(
    [
      expense("a", "2026-11-10", "100.00"),
      expense("b", "2026-11-12", "200.00"),
      expense("c", "2026-11-12", "300.00"),
    ],
    {},
  );
  const sums = spentByDay(rows.map((r) => r.row));
  expect(sums.get("2026-11-12")).toEqual([{ currency: "UZS", amount: "-500.00" }]);
  expect(sums.has("2026-11-10")).toBe(false);
});
