import { matches } from "@/lib/search";

// What the field offers first for its text, above what the ⌘K engine
// finds: paying a payment due whose name has the words typed, and records
// written lately that start so ("так" offers "Такси 45 000"). The empty
// field offers the recent records only when asked (↓): a click means typing.

const words = (q: string) => q.length >= 2 && !/\d/.test(q);

export function againFor(q: string, recent: string[], asked: boolean): string[] {
  if (!q) return asked ? recent : [];
  if (!words(q)) return [];
  const typed = q.toLocaleLowerCase();
  return recent.filter((r) => r.toLocaleLowerCase().startsWith(typed));
}

export const dueFor = <T>(q: string, due: T[], title: (d: T) => string): T[] =>
  words(q) ? due.filter((d) => matches(title(d), q)) : [];
