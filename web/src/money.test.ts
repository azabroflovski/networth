import { describe, expect, test } from "bun:test";
import { formatAmount, formatAmountParts, parseAmount, toDecimal } from "./money";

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
