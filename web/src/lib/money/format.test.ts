import { describe, expect, test } from "bun:test";
import { type Context, formatParts, joinParts, type MoneyOptions } from "./format";

const en: Context = { locale: "en", format: "full", exponent: 2, whole: false };
const text = (amount: string, c: Partial<Context> = {}, o?: MoneyOptions) =>
  joinParts(formatParts(amount, "UZS", { ...en, ...c }, o));

describe("full", () => {
  test("keeps every digit", () => {
    expect(text("90071992547409.94", {}, { code: false })).toBe("90,071,992,547,409.94");
    expect(text("-1250.50")).toBe("−1,250.50 UZS");
  });

  test("an estimate leaves its zero fraction out, in any currency", () => {
    expect(text("902.00", {}, { approx: true })).toBe("≈ 902 UZS");
    expect(text("902.00", {}, { whole: true, code: false })).toBe("902");
    expect(text("902.50", {}, { approx: true })).toBe("≈ 902.50 UZS");
  });

  test("a zero fraction is left out only in a whole currency", () => {
    expect(text("184500.00", { whole: true })).toBe("184,500 UZS");
    expect(text("184500.50", { whole: true })).toBe("184,500.50 UZS");
    expect(text("1240.00")).toBe("1,240.00 UZS");
  });

  test("in parts, the fraction apart", () => {
    expect(formatParts("-1250.50", "USD", en)).toEqual({
      prefix: "−",
      number: "1,250",
      fraction: ".50",
      code: "USD",
    });
  });
});

describe("compact", () => {
  const compact = { format: "compact" as const };

  test("shortens thousands and more, in the language's words", () => {
    expect(text("57203512", { ...compact, exponent: 0 })).toBe("57.2M UZS");
    expect(text("-7144824.00", compact, { code: false })).toBe("−7.1M");
    expect(text("13769113", { ...compact, exponent: 0, locale: "ru" }, { code: false })).toBe(
      "13,8 млн",
    );
  });

  test("below a thousand there is nothing to shorten", () => {
    expect(text("950.50", compact, { code: false })).toBe("950.50");
  });

  test("an option overrides the user's format", () => {
    expect(text("57203512.00", compact, { format: "full", code: false })).toBe("57,203,512.00");
  });
});

test("sign and estimate", () => {
  expect(text("13.00", {}, { sign: "always", code: false })).toBe("+13.00");
  expect(text("0.00", {}, { sign: "always", code: false })).toBe("0.00");
  expect(text("-13.00", {}, { sign: "never", code: false })).toBe("13.00");
  expect(text("5.00", {}, { approx: true })).toBe("≈ 5 UZS");
});
