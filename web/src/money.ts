export type ParseError = "empty" | "invalid" | "too_precise";
export type ParseResult = { ok: true; value: string } | { ok: false; error: ParseError };

export function parseAmount(input: string, exponent: number): ParseResult {
  const text = input.replace(/[\s  ]/g, "").replace(/,/g, ".");
  if (text === "") return { ok: false, error: "empty" };

  let total = 0n;
  for (const term of text.split("+")) {
    const match = /^(\d+)(?:\.(\d*))?$/.exec(term);
    if (!match) return { ok: false, error: "invalid" };
    const [, whole = "", fraction = ""] = match;
    if (fraction.length > exponent) return { ok: false, error: "too_precise" };
    total += BigInt(whole + fraction.padEnd(exponent, "0"));
  }
  return { ok: true, value: toDecimal(total, exponent) };
}

export function toDecimal(minor: bigint, exponent: number): string {
  const sign = minor < 0n ? "-" : "";
  const digits = (minor < 0n ? -minor : minor).toString().padStart(exponent + 1, "0");
  if (exponent === 0) return sign + digits;
  return `${sign}${digits.slice(0, -exponent)}.${digits.slice(-exponent)}`;
}

const wholeCurrencies = new Set(["UZS"]);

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
  const hidden = currency !== undefined && wholeCurrencies.has(currency) && !/[1-9]/.test(fraction);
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
  if (!/[1-9]/.test(decimal)) return decimal.replace("-", "");
  return decimal.startsWith("-") ? decimal.slice(1) : `-${decimal}`;
}
