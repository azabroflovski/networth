import { caretAfter, groupTyped, keptBefore } from "@/lib/money";
import { normalize, startsWith, words } from "@/lib/search";

// The language of the field: what a typed line says, read without guessing.
// "кофе 30000", "обед 12 eur", "такси 500 нал". Guesses (which account,
// which category) are the draft's, not this file's.

// Currency signs and words people write next to an amount; a code ("usd")
// is read too, if it is one of the known ones.
const CURRENCY_WORDS: Record<string, string> = {
  $: "USD",
  "€": "EUR",
  "£": "GBP",
  "₽": "RUB",
  р: "RUB",
  руб: "RUB",
  "₸": "KZT",
  сум: "UZS",
};

const currencyOf = (word: string, codes: string[]) =>
  CURRENCY_WORDS[normalize(word)] ?? codes.find((code) => code === word.toUpperCase());

export type Entry = { description: string; amount: string; currency?: string };

// "кофе 30000", "30 000 кофе", "такси 12,50", "обед 12 eur", "кофе $5": what
// was bought, for how much and, if written, in what currency (`codes` are the
// known ones). Spaces between thousands are allowed, a comma reads as the
// point; without a description and an amount it is not an entry, unless
// `bare` (the rest of the line said what it is: "с карты на нал 5000").
export function parseEntry(text: string, codes: string[] = [], bare = false): Entry | null {
  const number = String.raw`\d[\d  ]*(?:[.,]\d+)?`;
  const signs = [...Object.keys(CURRENCY_WORDS), ...codes]
    .toSorted((a, b) => b.length - a.length)
    .map((word) => word.replace(/[$]/g, "\\$&"));
  const sign = String.raw`(${signs.join("|")})(?![\p{L}])`;
  const money = String.raw`(?:${sign}\s*)?(${number})(?:\s*${sign})?`;
  const trimmed = text.trim();
  const alone = bare ? trimmed.match(new RegExp(String.raw`^${money}$`, "iu")) : null;
  const tail = alone ? null : trimmed.match(new RegExp(String.raw`^(.*\D)\s+${money}$`, "iu"));
  const head =
    alone || tail ? null : trimmed.match(new RegExp(String.raw`^${money}\s+(\D.*)$`, "iu"));
  const [description, before, raw, after] = alone
    ? ["", alone[1], alone[2]!, alone[3]]
    : tail
      ? [tail[1]!, tail[2], tail[3]!, tail[4]]
      : head
        ? [head[4]!, head[1], head[2]!, head[3]]
        : [];
  if (!raw || (before && after)) return null;
  const word = before ?? after;
  const amount = raw.replace(/[  ]/g, "").replace(",", ".");
  if ((!description?.trim() && !alone) || !/^\d+(\.\d+)?$/.test(amount) || Number(amount) === 0)
    return null;
  return {
    description: description!.trim(),
    amount,
    ...(word ? { currency: currencyOf(word, codes) } : {}),
  };
}

// Whether a word names something by the start of a word of its name,
// either layout and in another form too: "нал" and "наличных" name
// "Наличные", "карты" names "Карта", "Саше" names "Саша".
export function names(word: string, name: string): boolean {
  if (/\d/.test(word)) return false;
  const stems = [word, word.slice(0, -1), word.slice(0, -2)].filter(
    (stem, i) => stem.length >= [2, 3, 4][i]!,
  );
  return words(name).some((w) => stems.some((stem) => startsWith(w, stem)));
}

// "кофе 300 нал": what the last word names, and the text before it. Null
// when the word names nothing or is all there is.
export function namedAtEnd<T extends { name: string }>(
  text: string,
  things: T[],
): { named: T[]; rest: string } | null {
  const match = text.trim().match(/^(.*\S)\s+(\S{2,})$/);
  if (!match) return null;
  const named = things.filter((thing) => names(match[2]!, thing.name));
  return named.length ? { named, rest: match[1]! } : null;
}

// Words that say which way money goes between two accounts: "с карты на
// нал", "from card to cash".
const FROM_WORDS = ["с", "со", "from"];
const TO_WORDS = ["на", "в", "to"];

// Words that say money went to a person or came from one: "дал Саше",
// "взял у Бобура". "вернул" goes either way: "Саша вернул" (from him),
// "вернул Саше" (to him).
const GIVE_WORDS = ["дал", "дала", "отдал", "отдала", "одолжил", "одолжила", "lent", "gave"];
const GET_WORDS = ["взял", "взяла", "получил", "получила", "borrowed", "got"];
const RETURN_WORDS = ["вернул", "вернула", "returned", "repaid"];

type Named = { id: string; name: string };

const named = (word: string | undefined, things: Named[]) =>
  word ? things.filter((t) => names(word, t.name)).map((t) => t.id) : [];

// Takes the words that name accounts with a way ("с карты", "на нал") and,
// with a word of giving or getting, the person: what is left is read as
// usual.
function ways(text: string, known: Known) {
  const tokens = text.trim().split(/\s+/).filter(Boolean);
  const kept: string[] = [];
  const found: { from: string[]; to: string[]; people: string[]; direction?: "to" | "from" } = {
    from: [],
    to: [],
    people: [],
  };

  for (let i = 0; i < tokens.length; i++) {
    const word = normalize(tokens[i]!);
    const way = FROM_WORDS.includes(word) ? "from" : TO_WORDS.includes(word) ? "to" : null;
    const accounts = way ? named(tokens[i + 1], known.accounts) : [];
    if (way && accounts.length) {
      found[way] = accounts;
      i++;
    } else {
      kept.push(tokens[i]!);
    }
  }

  const verb = kept.findIndex((w) =>
    [...GIVE_WORDS, ...GET_WORDS, ...RETURN_WORDS].includes(normalize(w)),
  );
  const person = kept.findIndex((w, i) => i !== verb && named(w, known.people).length > 0);
  if (verb >= 0 && person >= 0) {
    const said = normalize(kept[verb]!);
    found.people = named(kept[person], known.people);
    found.direction = GIVE_WORDS.includes(said)
      ? "to"
      : GET_WORDS.includes(said)
        ? "from"
        : person < verb
          ? "from"
          : "to";
    const drop = new Set([verb, person]);
    // "взял у Бобура": the "у" goes with the person.
    if (person > 0 && ["у", "from"].includes(normalize(kept[person - 1]!))) drop.add(person - 1);
    return { ...found, rest: kept.filter((_, i) => !drop.has(i)).join(" ") };
  }
  return { ...found, rest: kept.join(" ") };
}

// Words that say money came in, and short forms of them: "зарплата 500000"
// and "зп" are an income even before one was ever written. The form a word
// is in does not matter ("зарплату", "премии").
const INCOME_WORDS = [
  "зарплата",
  "аванс",
  "премия",
  "бонус",
  "кэшбэк",
  "кешбэк",
  "проценты",
  "дивиденды",
  "стипендия",
  "пенсия",
  "salary",
  "paycheck",
  "bonus",
  "cashback",
  "interest",
  "dividends",
];
const SHORT: Record<string, string> = { зп: "зарплата", "з/п": "зарплата" };

// The income word the text has (in its full form), or null.
export function incomeWord(text: string): string | null {
  for (const word of words(text)) {
    if (SHORT[word]) return SHORT[word];
    const found = INCOME_WORDS.find((full) => {
      const stem = full.slice(0, Math.max(4, full.length - 2));
      return word.startsWith(stem) || (word.length >= 4 && full.startsWith(word));
    });
    if (found) return found;
  }
  return null;
}

// What a line says: what it is about, the amount and currency if written,
// the accounts its last word names (before or after the amount), those
// named with a way ("с карты на нал"), and a person money went to or came
// from ("дал Саше"). Ids of what is named; several when a word fits more.
export type Written = {
  description: string;
  amount?: string;
  currency?: string;
  named: string[];
  from: string[];
  to: string[];
  people: string[];
  direction?: "to" | "from";
};

export type Known = {
  accounts: Named[];
  people: Named[];
  currencies: string[];
};

// `bare`: an amount alone is an amount, not a search (the kind is picked).
export function read(text: string, known: Known, bare = false): Written {
  const { rest, ...found } = ways(text, known);
  bare ||= found.from.length + found.to.length + found.people.length > 0;
  const tail = namedAtEnd(rest, known.accounts);
  const before = tail && parseEntry(tail.rest, known.currencies, bare);
  if (before) return { ...before, named: tail.named.map((a) => a.id), ...found };
  const entry = parseEntry(rest, known.currencies, bare);
  if (!entry) return { description: rest.trim(), named: [], ...found };
  const inside = namedAtEnd(entry.description, known.accounts);
  return inside
    ? { ...entry, description: inside.rest, named: inside.named.map((a) => a.id), ...found }
    : { ...entry, named: [], ...found };
}

// The amount of a line regrouped as it is typed ("кофе 30000" reads "кофе
// 30 000"): what to put where, and where the caret goes, or null when
// nothing changes. Only the number read as the amount is grouped; another
// that was grouped while it was the amount ("билет 2026 года 15000") is
// ungrouped again. Only the grouping spaces (U+00A0) change, never the
// spaces typed, and the caret keeps its place among the other characters.
export function regroup(
  text: string,
  caret: number,
  known: Known,
): { from: number; to: number; insert: string; caret: number } | null {
  const digits = read(text, known).amount?.replace(".", "");
  const numbers = [...text.matchAll(/\d[\d \u00a0\u202f]*(?:[.,]\d+)?/g)].map((m) => ({
    from: m.index,
    raw: m[0].trimEnd(),
  }));
  const amount = digits ? numbers.findLast((n) => n.raw.replace(/\D/g, "") === digits) : undefined;
  let next = "";
  let at = 0;
  for (const n of numbers) {
    const shown = n === amount ? groupTyped(n.raw) : n.raw.replaceAll("\u00a0", "");
    next += text.slice(at, n.from) + shown;
    at = n.from + n.raw.length;
  }
  next += text.slice(at);
  if (next === text) return null;

  // One edit over what differs, so the browser keeps it as one step.
  let from = 0;
  while (text[from] === next[from]) from++;
  let end = 0;
  while (
    end < text.length - from &&
    end < next.length - from &&
    text[text.length - 1 - end] === next[next.length - 1 - end]
  )
    end++;
  return {
    from,
    to: text.length - end,
    insert: next.slice(from, next.length - end),
    caret: caretAfter(next, keptBefore(text, caret)),
  };
}

// A text put in whole (not typed), its amount grouped as if typed.
export function groupAmount(text: string, known: Known): string {
  const edit = regroup(text, text.length, known);
  return edit ? text.slice(0, edit.from) + edit.insert + text.slice(edit.to) : text;
}
