import { expect, test } from "bun:test";
import { newDraft, put, request, taken } from "./draft";

test("the workspace is made with the accounts added, or none", () => {
  const d = newDraft("Asia/Tashkent");
  expect(request(d, "ru", "Личное")).toEqual({
    name: "Личное",
    timezone: "Asia/Tashkent",
    language: "ru",
    accounts: [],
    base_currency: "UZS",
    idempotency_key: d.key,
  });
  expect(newDraft("UTC").key).not.toBe(d.key);

  d.name = " Дом ";
  put(d, { type: "savings", name: "Копилка", currency: "USD", opening_balance: "0" });
  expect(request(d, "ru", "Личное")).toMatchObject({
    name: "Дом",
    base_currency: "USD",
    accounts: [{ type: "savings", name: "Копилка", currency: "USD", opening_balance: "0" }],
  });
});

test("an account changes in place and keeps its key", () => {
  const d = newDraft("UTC");
  put(d, { type: "cash", name: "a", currency: "UZS", opening_balance: "1" });
  put(d, { type: "cash", name: "b", currency: "UZS", opening_balance: "2" });
  put(d, { type: "bank", name: "b2", currency: "UZS", opening_balance: "3" }, 1);
  expect(d.accounts.map((a) => [a.key, a.name])).toEqual([
    [0, "a"],
    [1, "b2"],
  ]);
});

test("a name taken by another account is caught, the one changed aside", () => {
  const d = newDraft("UTC");
  put(d, { type: "cash", name: "Наличные", currency: "UZS", opening_balance: "1" });
  expect(taken(d, " наличные ")).toBe(true);
  expect(taken(d, "наличные", 0)).toBe(false);
});
