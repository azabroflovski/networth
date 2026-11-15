import { expect, test } from "bun:test";
import { matches, otherLayout, parseEntry, startsWith } from "./search";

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

test("an entry is a description and an amount, either way round", () => {
  expect(parseEntry("кофе 30000")).toEqual({ description: "кофе", amount: "30000" });
  expect(parseEntry("кофе 30 000")).toEqual({ description: "кофе", amount: "30000" });
  expect(parseEntry("30 000 обед с друзьями")).toEqual({
    description: "обед с друзьями",
    amount: "30000",
  });
  expect(parseEntry("такси 12,50")).toEqual({ description: "такси", amount: "12.50" });
  expect(parseEntry("кофе")).toBeNull();
  expect(parseEntry("30000")).toBeNull();
  expect(parseEntry("кофе 0")).toBeNull();
});
