import type { Recurring } from "@/api/types";
import { toDecimal, toMinor } from "@/money";

export type Unit = Recurring["unit"];

// The schedules people actually use; any other comes from the API as is.
export const SCHEDULES = ["month:1", "month:3", "month:6", "year:1", "week:1", "week:2"] as const;

export function parseSchedule(value: string): { unit: Unit; every: number } {
  const [unit, every] = value.split(":");
  return { unit: unit as Unit, every: Number(every) };
}

// What a template costs in a year, rounded down to the minor unit.
export function yearly(amount: string, unit: Unit, every: number, exponent: number): string {
  const minor = toMinor(amount, exponent);
  const times = { week: 52n, month: 12n, year: 1n }[unit];
  return toDecimal((minor * times) / BigInt(every), exponent);
}

// Active templates of a type (expense by default) per currency: per month and
// per year.
export function costs(
  items: Recurring[],
  exponentOf: (currency: string) => number,
  type: "expense" | "income" = "expense",
) {
  const byCurrency = new Map<string, bigint>();
  for (const item of items) {
    if (item.type !== type || item.paused_at || !item.amount) continue;
    const exponent = exponentOf(item.currency);
    const year = toMinor(yearly(item.amount, item.unit, item.every, exponent), exponent);
    byCurrency.set(item.currency, (byCurrency.get(item.currency) ?? 0n) + year);
  }
  return [...byCurrency].map(([currency, year]) => {
    const exponent = exponentOf(currency);
    return {
      currency,
      month: toDecimal(year / 12n, exponent),
      year: toDecimal(year, exponent),
    };
  });
}
