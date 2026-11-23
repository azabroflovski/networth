import { expect, test } from "bun:test";
import { isZero, negate, sumDecimals, toDecimal, toMinor } from "./decimal";

test("toDecimal", () => {
  expect(toDecimal(5n, 2)).toBe("0.05");
  expect(toDecimal(-125050n, 2)).toBe("-1250.50");
  expect(toDecimal(1500n, 0)).toBe("1500");
  expect(toDecimal(1n, 3)).toBe("0.001");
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

test("isZero: no digit but zeros", () => {
  expect(isZero("0")).toBe(true);
  expect(isZero("-0.00")).toBe(true);
  expect(isZero("0.01")).toBe(false);
});
