import { describe, expect, test } from "bun:test";
import {
  daysBetween,
  formatDate,
  formatDay,
  formatMonth,
  formatMonthName,
  formatMonthOf,
  formatMonthShort,
  formatMonthSince,
  monthRange,
  shiftDays,
  shiftMonth,
  timeZoneOptions,
} from "./dates";

test("shifts across month and year boundaries", () => {
  expect(shiftDays("2026-03-01", -1)).toBe("2026-02-28");
  expect(shiftMonth("2026-01", -1)).toBe("2025-12");
  expect(shiftMonth("2026-12", 1)).toBe("2027-01");
});

test("month label without the year suffix", () => {
  expect(formatMonth("2026-11", "ru")).toBe("Ноябрь 2026");
  expect(formatMonth("2026-11", "en")).toBe("November 2026");
});

test("month range covers the whole month", () => {
  expect(monthRange("2026-02")).toEqual({ from: "2026-02-01", to: "2026-02-28" });
  expect(monthRange("2026-12")).toEqual({ from: "2026-12-01", to: "2026-12-31" });
});

test("time zones say their offset", () => {
  const tashkent = timeZoneOptions().find((z) => z.value === "Asia/Tashkent");
  expect(tashkent).toEqual({
    value: "Asia/Tashkent",
    label: "Asia/Tashkent",
    hint: "UTC+5",
    chip: "Tashkent, UTC+5",
  });
  const york = timeZoneOptions().find((z) => z.value === "America/New_York");
  expect(york?.chip).toMatch(/^New York, UTC-[45]$/);
  expect(timeZoneOptions().find((z) => z.value === "UTC")?.chip).toBe("UTC");
});

describe("formatMonthSince", () => {
  test("the month as it reads after since", () => {
    expect(formatMonthSince("2026-09", "ru")).toBe("сентября 2026");
    expect(formatMonthSince("2026-09", "en")).toBe("September 2026");
  });
});

describe("month and date wording", () => {
  test("names, short names, with a year", () => {
    expect(formatMonthName("2026-10", "ru")).toBe("октябрь");
    expect(formatMonthOf("2026-10", "ru")).toBe("октября");
    expect(formatMonthShort("2026-09", "ru", true)).toBe("сент. 2026");
    expect(formatDate("2026-11-15", "ru")).toBe("15 ноября 2026 г.");
  });
});

test("whole days between two dates", () => {
  expect(daysBetween("2026-11-12", "2026-11-17")).toBe(5);
  expect(daysBetween("2026-11-17", "2026-11-17")).toBe(0);
  expect(daysBetween("2026-03-28", "2026-03-30")).toBe(2);
  expect(daysBetween("2026-12-31", "2027-01-01")).toBe(1);
});

test("a day says its year only when it is not this one", () => {
  const thisYear = new Date().getFullYear();
  expect(formatDay(`${thisYear}-12-15`, "ru")).toBe("15 декабря");
  expect(formatDay("2017-12-15", "ru")).toBe("15 декабря 2017 г.");
  expect(formatDay("2017-12-15", "en")).toBe("December 15, 2017");
});
