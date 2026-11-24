import { isZero, toMinor } from "./decimal";

// How an amount is shown, by name. A new format is a new entry in FORMATS
// (and its name among the user's settings); nothing else changes.
export type MoneyFormat = "compact" | "full";

export type MoneyOptions = {
  // The user's own by default; "full" where the exact amount is the point.
  format?: MoneyFormat;
  // "auto": a minus when negative; "always": a plus too; "never": neither.
  sign?: "auto" | "always" | "never";
  code?: boolean;
  approx?: boolean;
  // A zero fraction left out, as in a whole currency: an estimate is rounded
  // to whole units, its ",00" says nothing. Set by `approx` too.
  whole?: boolean;
};

// Everything a format needs, given rather than looked up: tests set it.
export type Context = { locale: string; format: MoneyFormat; exponent: number; whole: boolean };

// Shown in parts, so a fraction can be quieter and a code smaller:
// prefix "≈ −", number "57,2 млн" or "1 250", fraction ",50", code "UZS".
export type MoneyParts = { prefix: string; number: string; fraction: string; code: string };

type Shown = { number: string; fraction: string };

// "1 250 000", "1 250,50"; a zero fraction of a whole currency is left out.
function full(abs: string, c: Context): Shown {
  const parts = new Intl.NumberFormat(c.locale, {
    minimumFractionDigits: c.exponent,
    maximumFractionDigits: c.exponent,
  }).formatToParts(abs as Intl.StringNumericLiteral);
  const split = parts.findIndex((p) => p.type === "decimal");
  const join = (from: number, to?: number) =>
    parts
      .slice(from, to)
      .map((p) => p.value)
      .join("");
  const fraction = split === -1 ? "" : join(split);
  return {
    number: split === -1 ? join(0) : join(0, split),
    fraction: c.whole && isZero(fraction) ? "" : fraction,
  };
}

// "57,2 млн", "7,1 тыс."; in full below a thousand, where there is nothing
// to shorten. Intl reads the decimal string as it is, no float on the way.
function compact(abs: string, c: Context): Shown {
  if (toMinor(abs, c.exponent) < 1000n * 10n ** BigInt(c.exponent)) return full(abs, c);
  const number = new Intl.NumberFormat(c.locale, {
    notation: "compact",
    maximumFractionDigits: 1,
  }).format(abs as Intl.StringNumericLiteral);
  return { number, fraction: "" };
}

const FORMATS: Record<MoneyFormat, (abs: string, c: Context) => Shown> = { full, compact };

export const MONEY_FORMATS = Object.keys(FORMATS) as MoneyFormat[];

export function formatParts(
  amount: string,
  currency: string,
  c: Context,
  options: MoneyOptions = {},
): MoneyParts {
  const negative = amount.startsWith("-") && !isZero(amount);
  const abs = amount.replace(/^-/, "");
  const sign = options.sign ?? "auto";
  const mark =
    sign === "never" ? "" : negative ? "−" : sign === "always" && !isZero(amount) ? "+" : "";
  const whole = c.whole || !!options.whole || !!options.approx;
  const shown = FORMATS[options.format ?? c.format](abs, { ...c, whole });
  return {
    prefix: `${options.approx ? "≈ " : ""}${mark}`,
    ...shown,
    code: options.code === false ? "" : currency,
  };
}

// The parts as one string: "≈ 57,2 млн UZS", the code after a no-break space.
export const joinParts = (p: MoneyParts) =>
  `${p.prefix}${p.number}${p.fraction}${p.code ? ` ${p.code}` : ""}`;
