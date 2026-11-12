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

export function formatAmount(decimal: string, exponent: number, locale: string): string {
  const format = new Intl.NumberFormat(locale, {
    minimumFractionDigits: exponent,
    maximumFractionDigits: exponent,
  });
  const negative = decimal.startsWith("-");
  const digits = format.format(
    (negative ? decimal.slice(1) : decimal) as Intl.StringNumericLiteral,
  );
  return negative ? `\u2212${digits}` : digits;
}
