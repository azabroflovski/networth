export type ParseError = "empty" | "invalid" | "too_precise";
export type ParseResult = { ok: true; value: string } | { ok: false; error: ParseError };

const SUFFIX_DIGITS: Record<string, number> = { к: 3, k: 3, тыс: 3, м: 6, m: 6, млн: 6 };

// Parses an amount the way people write it: "200 000", "1250,5", "120+35",
// "25к", "1.2м", and "1м 250" = 1 250 000 — a bare number after a suffix
// counts in the next place down, as in speech ("a million two hundred fifty").
// A decimal amount with no digit but zeros: "0", "0.00", "-0.00".
export const isZero = (decimal: string) => !/[1-9]/.test(decimal);

export function parseAmount(input: string, exponent: number): ParseResult {
  const text = input
    .replace(/[\s\u00a0\u202f]/g, "")
    .replace(/,/g, ".")
    .toLowerCase();
  if (text === "") return { ok: false, error: "empty" };

  let total = 0n;
  for (const term of text.split("+")) {
    const minor = parseTerm(term, exponent);
    if (typeof minor !== "bigint") return { ok: false, error: minor };
    total += minor;
  }
  return { ok: true, value: toDecimal(total, exponent) };
}

// A term is a number, or descending places: "1м250к300". After the first
// place every part is a whole number below 1000.
function parseTerm(term: string, exponent: number): bigint | ParseError {
  const parts = [...term.matchAll(/(\d+)(?:\.(\d*))?(тыс|млн|к|k|м|m)?/g)];
  if (parts.length === 0 || parts.map((p) => p[0]).join("") !== term) return "invalid";

  let total = 0n;
  let place = Infinity;
  for (const [i, [, whole = "", fraction, suffix]] of parts.entries()) {
    const digits = suffix ? SUFFIX_DIGITS[suffix]! : i > 0 ? place - 3 : 0;
    if (i > 0 && (digits >= place || digits < 0 || fraction !== undefined || whole.length > 3))
      return "invalid";
    if (i < parts.length - 1 && !suffix) return "invalid";
    const scale = exponent + digits;
    if ((fraction ?? "").length > scale) return "too_precise";
    total += BigInt(whole + (fraction ?? "").padEnd(scale, "0"));
    place = digits;
  }
  return total;
}

export function toDecimal(minor: bigint, exponent: number): string {
  const sign = minor < 0n ? "-" : "";
  const digits = (minor < 0n ? -minor : minor).toString().padStart(exponent + 1, "0");
  if (exponent === 0) return sign + digits;
  return `${sign}${digits.slice(0, -exponent)}.${digits.slice(-exponent)}`;
}

const wholeCurrencies = new Set(["UZS"]);

// What an amount field shows. Thousands are grouped with a no-break space in
// every language (a comma would read as the decimal sign), the decimal sign
// follows the language; a zero fraction of a whole currency is hidden.
const GROUP = "\u00a0";
const groupDigits = (digits: string) => digits.replace(/\B(?=(\d{3})+(?!\d))/g, GROUP);
const decimalSign = (locale: string) => (locale.startsWith("ru") ? "," : ".");

export function formatInput(
  decimal: string,
  exponent: number,
  locale: string,
  currency?: string,
): string {
  const [whole = "", fraction = ""] = decimal.replace(/^-/, "").split(".");
  const hidden = exponent === 0 || (currency && wholeCurrencies.has(currency) && isZero(fraction));
  return groupDigits(whole) + (hidden ? "" : decimalSign(locale) + fraction);
}

// Regroups a plain number while it is typed; anything else (sums, suffixes)
// stays as written. Only spaces change, so the caret can be kept by counting
// the other characters before it.
export function groupTyped(text: string): string {
  const match = /^([\d\s\u00a0\u202f]*)([.,]\d*)?$/.exec(text);
  if (!match) return text;
  return groupDigits((match[1] ?? "").replace(/\D/g, "")) + (match[2] ?? "");
}

export function caretAfter(text: string, kept: number): number {
  if (kept === 0) return 0;
  let seen = 0;
  for (let i = 0; i < text.length; i++) {
    if (!/[\s\u00a0\u202f]/.test(text[i]!)) seen++;
    if (seen === kept) return i + 1;
  }
  return text.length;
}

export const keptBefore = (text: string, caret: number) =>
  text.slice(0, caret).replace(/[\s\u00a0\u202f]/g, "").length;

export function formatAmount(
  decimal: string,
  exponent: number,
  locale: string,
  currency?: string,
): string {
  const { whole, fraction } = formatAmountParts(decimal, exponent, locale, currency);
  return whole + fraction;
}

export function formatAmountParts(
  decimal: string,
  exponent: number,
  locale: string,
  currency?: string,
): { whole: string; fraction: string } {
  const format = new Intl.NumberFormat(locale, {
    minimumFractionDigits: exponent,
    maximumFractionDigits: exponent,
  });
  const negative = decimal.startsWith("-");
  const parts = format
    .formatToParts((negative ? decimal.slice(1) : decimal) as Intl.StringNumericLiteral)
    .map((part) => [part.type, part.value] as const);
  const split = parts.findIndex(([type]) => type === "decimal");
  const text = (from: number, to?: number) =>
    parts
      .slice(from, to)
      .map(([, value]) => value)
      .join("");
  const whole = split === -1 ? text(0) : text(0, split);
  const fraction = split === -1 ? "" : text(split);
  const hidden = currency !== undefined && wholeCurrencies.has(currency) && isZero(fraction);
  return {
    whole: negative ? `\u2212${whole}` : whole,
    fraction: hidden ? "" : fraction,
  };
}

export function toMinor(decimal: string, exponent: number): bigint {
  const negative = decimal.startsWith("-");
  const [whole = "0", fraction = ""] = (negative ? decimal.slice(1) : decimal).split(".");
  if (fraction.length > exponent) throw new Error(`${decimal} has more than ${exponent} decimals`);
  const minor = BigInt(whole + fraction.padEnd(exponent, "0"));
  return negative ? -minor : minor;
}

export function sumDecimals(values: string[]): string {
  const exponent = Math.max(0, ...values.map((v) => v.split(".")[1]?.length ?? 0));
  return toDecimal(
    values.reduce((total, v) => total + toMinor(v, exponent), 0n),
    exponent,
  );
}

export function negate(decimal: string): string {
  if (isZero(decimal)) return decimal.replace("-", "");
  return decimal.startsWith("-") ? decimal.slice(1) : `-${decimal}`;
}

// The currency people likely keep money in where the browser's clock is set,
// for the first account; the user changes it in the form.
const CURRENCY_BY_ZONE: Record<string, string> = {
  "Asia/Tashkent": "UZS",
  "Asia/Samarkand": "UZS",
  "Europe/Moscow": "RUB",
  "Asia/Almaty": "KZT",
  "Asia/Bishkek": "KGS",
  "Europe/Kiev": "UAH",
  "Europe/Kyiv": "UAH",
  "Europe/Minsk": "BYN",
  "Europe/Istanbul": "TRY",
  "Asia/Dubai": "AED",
};

export function localCurrency(timeZone: string): string | null {
  if (CURRENCY_BY_ZONE[timeZone]) return CURRENCY_BY_ZONE[timeZone];
  if (timeZone.startsWith("Europe/")) return "EUR";
  return null;
}
