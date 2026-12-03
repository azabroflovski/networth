import { computed, ref, watch } from "vue";
import { failedToLoad } from "@/app/notice";
import type { TransactionTotals } from "@/lib/api/types";
import { isZero } from "@/lib/money";
import { store } from "@/workspace/store";
import type { Range } from "@/workspace/transactionList";
import { transactionTotals } from "@/workspace/transactions";

export type Side = "spent" | "received";

// What the operations a query finds came to, summed by the server over all
// of them (the pages not loaded too), the same way as the report; again
// after anything in the list changes, as an edit moves the sums. `sums`:
// a side by currency; `estimated`: a side in several currencies with a rate
// for each, as one estimate in the base currency.
export function useTotals(query: () => Range) {
  const totals = ref<TransactionTotals | null>(null);
  let latest = 0;
  watch(
    [() => JSON.stringify(query()), () => store.transactions],
    async () => {
      const load = ++latest;
      const found = await transactionTotals(query()).catch((e) => (failedToLoad(e), null));
      if (load === latest) totals.value = found;
    },
    { immediate: true },
  );
  const sums = (side: Side) => totals.value?.currencies.filter((c) => !isZero(c[side])) ?? [];
  const sides = computed(() => (["spent", "received"] as const).filter((s) => sums(s).length));
  const estimated = (side: Side) => {
    const total = totals.value?.total[side];
    return total && total.parts.length > 1 && !total.missing.length ? total : null;
  };
  return { totals, sums, sides, estimated };
}
