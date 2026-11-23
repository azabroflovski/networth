import { describe, expect, test } from "bun:test";
import type { Account } from "@/lib/api/types";
import { accountLabelAmong } from "./accountLabel";

const account = (id: string, name: string, currency: string, extra: Partial<Account> = {}) =>
  ({ id, name, currency, type: "card", archived_at: null, ...extra }) as Account;

describe("accountLabel", () => {
  test("the name alone, or with the currency when another account shares it", () => {
    const sums = account("1", "Карта", "UZS");
    const dollars = account("2", "карта", "USD");
    const cash = account("3", "Наличные", "UZS");
    const all = [sums, dollars, cash];
    expect(accountLabelAmong(sums, all)).toBe("Карта · UZS");
    expect(accountLabelAmong(dollars, all)).toBe("карта · USD");
    expect(accountLabelAmong(cash, all)).toBe("Наличные");
  });

  test("archived accounts and people's do not count as namesakes", () => {
    const card = account("1", "Карта", "UZS");
    const all = [
      card,
      account("2", "Карта", "USD", { archived_at: "2026-11-01T00:00:00Z" }),
      account("3", "Карта", "EUR", { type: "person" }),
    ];
    expect(accountLabelAmong(card, all)).toBe("Карта");
  });
});
