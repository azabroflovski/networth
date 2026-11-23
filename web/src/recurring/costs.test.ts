import { expect, test } from "bun:test";
import { shareOfIncome } from "./costs";

const uzs = (amount: string) => ({ amount, currency: "UZS" });

test("the share of income that payments take, only in one currency", () => {
  expect(shareOfIncome(uzs("724300"), uzs("15000000"), 0)).toBe(4);
  expect(shareOfIncome(uzs("724300"), { amount: "100", currency: "USD" }, 0)).toBeNull();
  expect(shareOfIncome(uzs("724300"), uzs("0"), 0)).toBeNull();
  expect(shareOfIncome(uzs("724300"), null, 0)).toBeNull();
});
