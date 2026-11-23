import { describe, expect, test } from "bun:test";
import { localCurrency } from "./local";

describe("localCurrency", () => {
  test("by the clock's zone, euro for the rest of Europe, AUD for Australia, else unknown", () => {
    expect(localCurrency("Asia/Tashkent")).toBe("UZS");
    expect(localCurrency("Europe/London")).toBe("GBP");
    expect(localCurrency("Europe/Berlin")).toBe("EUR");
    expect(localCurrency("America/New_York")).toBe("USD");
    expect(localCurrency("Australia/Sydney")).toBe("AUD");
    expect(localCurrency("Europe/Moscow")).toBe("RUB");
    expect(localCurrency("Europe/Berlin")).toBe("EUR");
    expect(localCurrency("Antarctica/Troll")).toBeNull();
  });
});
