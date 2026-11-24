import { computed } from "vue";
import { useRoute, useRouter } from "vue-router";
import { isOpenOwn } from "@/accounts/own";
import { useShownCurrency } from "@/rates/choice";
import { store } from "@/workspace/store";

// What money the report counts and in what currency, two separate choices,
// both kept in the address so a link or Back shows the same:
// ?accounts=id,id (all of them when none) and ?in=USD (useShownCurrency).
export function useReportScope() {
  const route = useRoute();
  const router = useRouter();
  const { shownIn } = useShownCurrency();

  // Own accounts, not people's: a debt with a person has its own page.
  const accounts = computed(() => store.accounts.filter(isOpenOwn));
  const accountIds = computed<string[]>(() => {
    const asked = route.query.accounts;
    if (typeof asked !== "string" || !asked) return [];
    return asked.split(",").filter((id) => accounts.value.some((a) => a.id === id));
  });
  const setAccounts = (ids: string[]) =>
    router.replace({ query: { ...route.query, accounts: ids.length ? ids.join(",") : undefined } });

  return { accounts, accountIds, shownIn, setAccounts };
}
