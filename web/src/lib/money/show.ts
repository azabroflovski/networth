import { ref } from "vue";
import { locale } from "@/lib/i18n";
import { exponentOf, isWhole } from "./currencies";
import { formatParts, joinParts, type MoneyFormat, type MoneyOptions } from "./format";

// Amounts as the app shows them: in the user's format (`moneyFormat`, from
// their settings), in the app's language, each currency by its own minor
// units. Apart from the rest of money, which needs neither.
export const moneyFormat = ref<MoneyFormat>("compact");
export const moneyParts = (amount: string, currency: string, options?: MoneyOptions) =>
  formatParts(
    amount,
    currency,
    {
      locale: locale.value,
      format: moneyFormat.value,
      exponent: exponentOf(currency),
      whole: isWhole(currency),
    },
    options,
  );

// "57,2 млн UZS"; "57 203 512 UZS" in full.
export const money = (amount: string, currency: string, options?: MoneyOptions) =>
  joinParts(moneyParts(amount, currency, options));

// The amount exactly, whatever the user's format: what a short one stands for.
export const moneyExact = (amount: string, currency: string, options?: MoneyOptions) =>
  money(amount, currency, { ...options, format: "full" });
