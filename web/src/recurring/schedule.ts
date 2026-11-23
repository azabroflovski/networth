import type { Recurring } from "@/lib/api/types";

export type Unit = Recurring["unit"];

// The schedules people actually use; any other comes from the API as is.
export const SCHEDULES = ["month:1", "month:3", "month:6", "year:1", "week:1", "week:2"] as const;

export function parseSchedule(value: string): { unit: Unit; every: number } {
  const [unit, every] = value.split(":");
  return { unit: unit as Unit, every: Number(every) };
}
