import { describe, expect, test } from "bun:test";
import {
  caretAfter,
  formatAmount,
  formatAmountParts,
  formatInput,
  isZero,
  groupTyped,
  keptBefore,
  localCurrency,
  negate,
  parseAmount,
  sumDecimals,
  toDecimal,
  toMinor,
} from "./money";

describe("parseAmount", () => {
  test("accepts spaces, comma and missing fraction", () => {
    expect(parseAmount("200 000", 2)).toEqual({ ok: true, value: "200000.00" });
    expect(parseAmount("1250,5", 2)).toEqual({ ok: true, value: "1250.50" });
    expect(parseAmount("1 250.50", 2)).toEqual({ ok: true, value: "1250.50" });
    expect(parseAmount("7.", 2)).toEqual({ ok: true, value: "7.00" });
  });

  test("sums terms exactly", () => {
    expect(parseAmount("120+35", 2)).toEqual({ ok: true, value: "155.00" });
    expect(parseAmount("0.1+0.2", 2)).toEqual({ ok: true, value: "0.30" });
  });

  test("thousands and millions by suffix", () => {
    expect(parseAmount("25к", 2)).toEqual({ ok: true, value: "25000.00" });
    expect(parseAmount("25 K", 2)).toEqual({ ok: true, value: "25000.00" });
    expect(parseAmount("1.2м", 2)).toEqual({ ok: true, value: "1200000.00" });
    expect(parseAmount("1,5млн", 0)).toEqual({ ok: true, value: "1500000" });
    expect(parseAmount("3тыс+500", 2)).toEqual({ ok: true, value: "3500.00" });
    expect(parseAmount("1.23456к", 2)).toEqual({ ok: true, value: "1234.56" });
    expect(parseAmount("1.234567к", 2)).toEqual({ ok: false, error: "too_precise" });
    expect(parseAmount("25кк", 2)).toEqual({ ok: false, error: "invalid" });
  });

  test("a bare number after a suffix counts in the next place down", () => {
    expect(parseAmount("1m 250", 2)).toEqual({ ok: true, value: "1250000.00" });
    expect(parseAmount("1м 250к", 2)).toEqual({ ok: true, value: "1250000.00" });
    expect(parseAmount("1м 250к 300", 2)).toEqual({ ok: true, value: "1250300.00" });
    expect(parseAmount("25к 500", 2)).toEqual({ ok: true, value: "25500.00" });
    expect(parseAmount("1м 5", 2)).toEqual({ ok: true, value: "1005000.00" });
    expect(parseAmount("1м 250+35", 2)).toEqual({ ok: true, value: "1250035.00" });
  });

  test("places must go down and stay below a thousand", () => {
    for (const input of ["1м 2500", "250к 1м", "25к 500 3", "1м 250.5", "1м 250к 300 4", "25 к1м"])
      expect(parseAmount(input, 2)).toEqual({ ok: false, error: "invalid" });
    expect(parseAmount("90071992547409.93+0.01", 2)).toEqual({
      ok: true,
      value: "90071992547409.94",
    });
  });

  test("rejects extra precision instead of rounding", () => {
    expect(parseAmount("1.5", 0)).toEqual({ ok: false, error: "too_precise" });
    expect(parseAmount("1.005", 2)).toEqual({ ok: false, error: "too_precise" });
  });

  test("rejects empty and malformed input", () => {
    expect(parseAmount("  ", 2)).toEqual({ ok: false, error: "empty" });
    expect(parseAmount("12a", 2)).toEqual({ ok: false, error: "invalid" });
    expect(parseAmount("-5", 2)).toEqual({ ok: false, error: "invalid" });
    expect(parseAmount("1++2", 2)).toEqual({ ok: false, error: "invalid" });
    expect(parseAmount(".5", 2)).toEqual({ ok: false, error: "invalid" });
  });
});

test("toDecimal", () => {
  expect(toDecimal(5n, 2)).toBe("0.05");
  expect(toDecimal(-125050n, 2)).toBe("-1250.50");
  expect(toDecimal(1500n, 0)).toBe("1500");
  expect(toDecimal(1n, 3)).toBe("0.001");
});

test("formatAmount keeps every digit", () => {
  expect(formatAmount("90071992547409.94", 2, "en")).toBe("90,071,992,547,409.94");
  expect(formatAmount("1250.50", 2, "en")).toBe("1,250.50");
  expect(formatAmount("-1250.50", 2, "en")).toBe("\u22121,250.50");
});

test("formatAmountParts splits the fraction for display", () => {
  expect(formatAmountParts("-1250.50", 2, "en")).toEqual({ whole: "\u22121,250", fraction: ".50" });
  expect(formatAmountParts("1500", 0, "en")).toEqual({ whole: "1,500", fraction: "" });
});

test("zero fraction is hidden only in currencies without minor units in practice", () => {
  expect(formatAmount("184500.00", 2, "en", "UZS")).toBe("184,500");
  expect(formatAmount("184500.50", 2, "en", "UZS")).toBe("184,500.50");
  expect(formatAmount("-1240.00", 2, "en", "UZS")).toBe("\u22121,240");
  expect(formatAmount("1240.00", 2, "en", "USD")).toBe("1,240.00");
  expect(formatAmount("1240.00", 2, "en")).toBe("1,240.00");
});

test("toMinor, sumDecimals, negate", () => {
  expect(toMinor("-1250.5", 2)).toBe(-125050n);
  expect(toMinor("7", 2)).toBe(700n);
  expect(() => toMinor("1.005", 2)).toThrow();
  expect(sumDecimals(["90071992547409.93", "0.01", "-5.00"])).toBe("90071992547404.94");
  expect(sumDecimals([])).toBe("0");
  expect(negate("12.50")).toBe("-12.50");
  expect(negate("-12.50")).toBe("12.50");
  expect(negate("0.00")).toBe("0.00");
});

describe("amount field", () => {
  test("shows thousands with spaces and the language's decimal sign", () => {
    expect(formatInput("1250000.50", 2, "ru")).toBe("1\u00a0250\u00a0000,50");
    expect(formatInput("1250000.50", 2, "en")).toBe("1\u00a0250\u00a0000.50");
    expect(formatInput("250000.00", 2, "ru", "UZS")).toBe("250\u00a0000");
    expect(formatInput("1200", 0, "ru")).toBe("1\u00a0200");
  });

  test("groups a plain number while typing, leaves the rest as typed", () => {
    expect(groupTyped("1250000")).toBe("1\u00a0250\u00a0000");
    expect(groupTyped("12 50,5")).toBe("1\u00a0250,5");
    expect(groupTyped("1250,")).toBe("1\u00a0250,");
    expect(groupTyped("25к")).toBe("25к");
    expect(groupTyped("1200+35")).toBe("1200+35");
  });

  test("keeps the caret after the same characters", () => {
    const typed = "12500";
    const kept = keptBefore(typed, 3);
    const grouped = groupTyped(typed);
    expect(grouped.slice(0, caretAfter(grouped, kept)).replace(/\D/g, "")).toBe("125");
    expect(caretAfter("1\u00a0250", 0)).toBe(0);
    expect(caretAfter("1\u00a0250", 2)).toBe(3);
  });
});

describe("localCurrency", () => {
  test("by the clock's zone, euro for the rest of Europe, else unknown", () => {
    expect(localCurrency("Asia/Tashkent")).toBe("UZS");
    expect(localCurrency("Europe/Moscow")).toBe("RUB");
    expect(localCurrency("Europe/Berlin")).toBe("EUR");
    expect(localCurrency("America/New_York")).toBeNull();
  });
});

test("isZero: no digit but zeros", () => {
  expect(isZero("0")).toBe(true);
  expect(isZero("-0.00")).toBe(true);
  expect(isZero("0.01")).toBe(false);
});
