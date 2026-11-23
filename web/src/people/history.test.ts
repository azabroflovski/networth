import { expect, test } from "bun:test";
import type { Entry, Transaction } from "@/lib/api/types";
import { actionOf, type Step, steps, storyOf } from "./history";

const entry = (
  account_id: string,
  account_type: string,
  amount: string,
  currency = "UZS",
): Entry => ({
  account_id,
  account_name: account_id,
  account_type,
  currency,
  amount,
  category_id: null,
});

let n = 0;
const tx = (on: string, entries: Entry[], debts: Transaction["debts"]): Transaction => ({
  id: `t${++n}`,
  type: "debt",
  occurred_on: on,
  description: null,
  tag_ids: [],
  version: 1,
  idempotency_key: null,
  created_by: "u1",
  inserted_at: `${on}T10:00:00Z`,
  entries,
  exchange: null,
  debts,
});

const debt = (
  person_id: string,
  action: Transaction["debts"][number]["action"],
  amount: string,
  balance_after: string,
  currency = "UZS",
) => ({
  person_id,
  person_name: person_id,
  account_id: `${person_id}-${currency}`,
  currency,
  action,
  amount,
  balance_after,
});

test("steps read the person's debts as the server gives them, with my account", () => {
  const history = [
    tx(
      "2026-11-10",
      [entry("sasha-USD", "person", "10.00", "USD"), entry("Visa", "card", "-10.00", "USD")],
      [debt("sasha", "lend", "10.00", "10.00", "USD")],
    ),
    tx(
      "2026-11-09",
      [entry("Cash", "cash", "500000.00"), entry("sasha-UZS", "person", "-500000.00")],
      [debt("sasha", "get_back", "-500000.00", "-200000.00")],
    ),
    tx(
      "2026-11-02",
      [entry("exp", "expense", "100.00"), entry("sasha-UZS", "person", "-100.00")],
      [debt("sasha", "written_off", "-100.00", "300000.00")],
    ),
    tx(
      "2026-11-01",
      [entry("bobur-UZS", "person", "5.00"), entry("Cash", "cash", "-5.00")],
      [debt("bobur", "lend", "5.00", "5.00")],
    ),
  ];

  expect(
    steps(history, "sasha").map((s) => [s.kind, s.mine, s.amount, s.after, s.currency]),
  ).toEqual([
    ["lend", "Visa", "10.00", "10.00", "USD"],
    ["get_back", "Cash", "-500000.00", "-200000.00", "UZS"],
    ["written_off", null, "-100.00", "300000.00", "UZS"],
  ]);
});

test("the words of a move follow who owes whom before it", () => {
  expect(actionOf("to", "0.00")).toBe("lend");
  expect(actionOf("to", "300.00")).toBe("lend");
  expect(actionOf("to", "-300.00")).toBe("repay");
  expect(actionOf("from", "0.00")).toBe("borrow");
  expect(actionOf("from", "300.00")).toBe("get_back");
  expect(actionOf("from", "-300.00")).toBe("borrow");
});

const step = (on: string, amount: string, after: string, currency = "UZS"): Step => ({
  tx: { occurred_on: on } as Transaction,
  kind: "lend",
  currency,
  amount,
  mine: null,
  after,
});

test("the story totals the open debt since it was last settled", () => {
  // Newest first, as the page shows them: settled once, then lent and partly
  // paid back twice.
  const all = [
    step("2026-10-20", "-50000.00", "250000.00"),
    step("2026-10-10", "-200000.00", "300000.00"),
    step("2026-09-20", "500000.00", "500000.00"),
    step("2026-08-05", "-100.00", "0.00"),
    step("2026-08-01", "100.00", "100.00"),
  ];
  expect(storyOf(all, "UZS")).toEqual({ made: "500000.00", back: "250000.00", moves: 3 });
});

test("my debt is made by taking; another currency has no story", () => {
  const all = [
    step("2026-10-03", "-30.00", "-80.00", "USD"),
    step("2026-10-02", "-50.00", "-50.00", "USD"),
  ];
  expect(storyOf(all, "USD")).toEqual({ made: "80.00", back: null, moves: 2 });
  expect(storyOf(all, "UZS")).toEqual({ made: null, back: null, moves: 0 });
});
