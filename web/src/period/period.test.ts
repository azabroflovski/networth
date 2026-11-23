import { describe, expect, test } from "bun:test";
import { periodLabel, preset, shiftPeriod, weekOf, wholeMonth, wholeYear } from "./period";

const today = "2026-11-14"; // a Saturday

describe("presets", () => {
  test("days, Monday-to-Sunday weeks and months around today", () => {
    expect(preset("today", today)).toEqual({ from: today, to: today });
    expect(preset("yesterday", today)).toEqual({ from: "2026-11-13", to: "2026-11-13" });
    expect(preset("this_week", today)).toEqual({ from: "2026-11-09", to: "2026-11-15" });
    expect(preset("last_week", today)).toEqual({ from: "2026-11-02", to: "2026-11-08" });
    expect(preset("this_month", today)).toEqual({ from: "2026-11-01", to: "2026-11-30" });
    expect(preset("last_month", today)).toEqual({ from: "2026-10-01", to: "2026-10-31" });
    expect(weekOf("2026-11-09")).toEqual({ from: "2026-11-09", to: "2026-11-15" });
    expect(preset("this_year", today)).toEqual({ from: "2026-01-01", to: "2026-12-31" });
    expect(preset("last_year", today)).toEqual({ from: "2025-01-01", to: "2025-12-31" });
  });
});

describe("shiftPeriod", () => {
  test("a month steps by months, whatever their length", () => {
    expect(shiftPeriod({ from: "2026-01-01", to: "2026-01-31" }, 1)).toEqual({
      from: "2026-02-01",
      to: "2026-02-28",
    });
  });

  test("a year steps by years", () => {
    expect(shiftPeriod({ from: "2026-01-01", to: "2026-12-31" }, -1)).toEqual({
      from: "2025-01-01",
      to: "2025-12-31",
    });
  });

  test("any other period steps by its days", () => {
    expect(shiftPeriod({ from: today, to: today }, -1)).toEqual({
      from: "2026-11-13",
      to: "2026-11-13",
    });
    expect(shiftPeriod({ from: "2026-11-09", to: "2026-11-15" }, 1)).toEqual({
      from: "2026-11-16",
      to: "2026-11-22",
    });
    expect(shiftPeriod({ from: "2026-10-30", to: "2026-11-02" }, -1)).toEqual({
      from: "2026-10-26",
      to: "2026-10-29",
    });
  });
});

describe("periodLabel", () => {
  test("a month by name, a day, days of one month, a span of months", () => {
    expect(periodLabel({ from: "2026-11-01", to: "2026-11-30" }, "ru", today)).toBe("Ноябрь 2026");
    expect(periodLabel({ from: today, to: today }, "ru", today)).toBe("14 нояб.");
    expect(periodLabel({ from: "2026-11-03", to: "2026-11-10" }, "ru", today)).toBe("3–10 нояб.");
    expect(periodLabel({ from: "2026-10-28", to: "2026-11-03" }, "ru", today)).toBe(
      "28 окт. – 3 нояб.",
    );
    expect(periodLabel({ from: "2025-12-30", to: "2025-12-30" }, "ru", today)).toBe(
      "30 дек. 2025 г.",
    );
  });

  test("a year by its number", () => {
    expect(periodLabel({ from: "2025-01-01", to: "2025-12-31" }, "ru", today)).toBe("2025");
    expect(wholeYear({ from: "2026-01-01", to: "2026-12-30" })).toBeNull();
  });

  test("whole months only", () => {
    expect(wholeMonth({ from: "2026-11-01", to: "2026-11-29" })).toBeNull();
    expect(wholeMonth(null)).toBeNull();
  });
});
