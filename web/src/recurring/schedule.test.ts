import { describe, expect, test } from "bun:test";
import { parseSchedule } from "./schedule";

describe("schedule", () => {
  test("parses a schedule value", () => {
    expect(parseSchedule("month:3")).toEqual({ unit: "month", every: 3 });
  });
});
