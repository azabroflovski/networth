import { computed } from "vue";
import { isZero } from "@/lib/money";
import { mostAccountsFirst } from "@/rates/choice";
import { store } from "@/workspace/store";

// Net worth per currency, the currency with most accounts first; one with
// nothing in it or owed is left out.
export const worthByCurrency = computed(() =>
  mostAccountsFirst(
    store.netWorth.filter((c) => !isZero(c.assets) || !isZero(c.liabilities)),
    (c) => c.currency,
  ),
);

// Currencies with no rate to the base one, left out of the one figure.
export const unrated = computed(() => store.netWorthTotal?.missing ?? []);
