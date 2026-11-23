// Amounts are decimal strings ("1250.50") and, for arithmetic, integers of
// minor units: no float anywhere.

// A decimal amount with no digit but zeros: "0", "0.00", "-0.00".
export const isZero = (decimal: string) => !/[1-9]/.test(decimal);

export function toDecimal(minor: bigint, exponent: number): string {
  const sign = minor < 0n ? "-" : "";
  const digits = (minor < 0n ? -minor : minor).toString().padStart(exponent + 1, "0");
  if (exponent === 0) return sign + digits;
  return `${sign}${digits.slice(0, -exponent)}.${digits.slice(-exponent)}`;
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

// A decimal as one would type it: "150000.00" reads "150000".
export const typedAmount = (decimal: string) => decimal.replace(/\.0+$/, "");

export function negate(decimal: string): string {
  if (isZero(decimal)) return decimal.replace("-", "");
  return decimal.startsWith("-") ? decimal.slice(1) : `-${decimal}`;
}
