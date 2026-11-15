// Text typed to find something by name: case and ё/е do not matter, and
// words typed in the other keyboard layout ("rfhnf" for "карта", "сфкв" for
// "card") are found too.

const EN = "`qwertyuiop[]asdfghjkl;'zxcvbnm,.";
const RU = "ёйцукенгшщзхъфывапролджэячсмитьбю";
const toRu = new Map([...EN].map((c, i) => [c, RU[i]!]));
const toEn = new Map([...RU].map((c, i) => [c, EN[i]!]));

export const normalize = (text: string) => text.toLocaleLowerCase().replaceAll("ё", "е");

// The same keys pressed in the other layout.
export function otherLayout(text: string): string {
  const lower = text.toLocaleLowerCase();
  const map = /[а-яё]/.test(lower) ? toEn : toRu;
  return [...lower].map((c) => map.get(c) ?? c).join("");
}

const words = (query: string) => normalize(query).split(/\s+/).filter(Boolean);

// Whether every typed word is somewhere in the text, as typed or in the
// other layout.
export function matches(text: string, query: string): boolean {
  const haystack = normalize(text);
  const has = (ws: string[]) => ws.length > 0 && ws.every((w) => haystack.includes(w));
  return has(words(query)) || has(words(otherLayout(query)));
}

// Whether the text starts with the first typed word, either way.
export function startsWith(text: string, query: string): boolean {
  const haystack = normalize(text);
  return [words(query)[0], words(otherLayout(query))[0]].some((w) => !!w && haystack.startsWith(w));
}

// "кофе 30000", "30 000 кофе", "такси 12,50": what was bought and for how
// much, to record it. Spaces between thousands are allowed, a comma reads as
// the point; without both parts it is not an entry.
export function parseEntry(text: string): { description: string; amount: string } | null {
  const number = String.raw`\d[\d  ]*(?:[.,]\d+)?`;
  const trimmed = text.trim();
  const match =
    trimmed.match(new RegExp(String.raw`^(.*\D)\s+(${number})$`)) ??
    trimmed.match(new RegExp(String.raw`^(${number})\s+(\D.*)$`));
  if (!match) return null;
  const [first, second] = [match[1]!.trim(), match[2]!.trim()];
  const [description, raw] = /^\d/.test(first) ? [second, first] : [first, second];
  const amount = raw.replace(/[  ]/g, "").replace(",", ".");
  if (!description || !/^\d+(\.\d+)?$/.test(amount) || Number(amount) === 0) return null;
  return { description, amount };
}
