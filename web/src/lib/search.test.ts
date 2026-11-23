import { expect, test } from "bun:test";
import { matches, otherLayout, startsWith } from "./search";

test("case and ё/е do not matter", () => {
  expect(matches("Расчёт с Сашей", "расчет")).toBe(true);
  expect(matches("Карта", "КАР")).toBe(true);
});

test("every word, in any order", () => {
  expect(matches("Наличные · USD", "usd нал")).toBe(true);
  expect(matches("Наличные · USD", "usd карта")).toBe(false);
});

test("words typed in the other layout", () => {
  expect(otherLayout("rfhnf")).toBe("карта");
  expect(otherLayout("сфкв")).toBe("card");
  expect(matches("Карта", "rfhn")).toBe(true);
  expect(matches("Visa card", "сфкв")).toBe(true);
  expect(startsWith("Карта", "rf")).toBe(true);
});

test("an empty query finds nothing by itself", () => {
  expect(matches("Карта", "  ")).toBe(false);
});
