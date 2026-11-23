import { expect, test } from "bun:test";
import { formatRate } from "./format";

test("formatRate: a fixed number of decimals, 4 below 10, else 2", () => {
  expect(formatRate("12010.4", "en")).toBe("12,010.40");
  expect(formatRate("3270.29", "en")).toBe("3,270.29");
  expect(formatRate("1.08345", "en")).toBe("1.0835");
  expect(formatRate("150", "en")).toBe("150.00");
});
