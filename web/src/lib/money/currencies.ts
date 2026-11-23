// What money needs to know of a currency, from the currency list once it is
// loaded: its minor units, and whether they are in use (UZS: tiyins exist on
// paper only, `cash_exponent` 0), so a whole amount shows without ",00".
type Known = { code: string; exponent: number; cash_exponent: number };

const known = new Map<string, Known>();

export function setCurrencies(list: Known[]) {
  known.clear();
  for (const c of list) known.set(c.code, c);
}

export const exponentOf = (currency: string) => known.get(currency)?.exponent ?? 2;

export function isWhole(currency: string) {
  const c = known.get(currency);
  return !!c && c.cash_exponent === 0 && c.exponent > 0;
}
