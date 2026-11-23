import { toMinor } from "@/lib/money";

type Amount = { amount: string; currency: string };

// The share of regular income that regular payments take, in whole percents;
// null unless both are in one currency and something comes in.
export function shareOfIncome(paid: Amount | null, got: Amount | null, exponent: number) {
  if (!paid || !got || paid.currency !== got.currency) return null;
  const income = toMinor(got.amount, exponent);
  if (income <= 0n) return null;
  return Number((toMinor(paid.amount, exponent) * 100n) / income);
}
