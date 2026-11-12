import { expect, test } from "bun:test";
import { formatMonth, shiftDays, shiftMonth } from "./dates";

test("shifts across month and year boundaries", () => {
  expect(shiftDays("2026-03-01", -1)).toBe("2026-02-28");
  expect(shiftMonth("2026-01", -1)).toBe("2025-12");
  expect(shiftMonth("2026-12", 1)).toBe("2027-01");
});

test("month label without the year suffix", () => {
  expect(formatMonth("2026-11", "ru")).toBe("Ноябрь 2026");
  expect(formatMonth("2026-11", "en")).toBe("November 2026");
});
