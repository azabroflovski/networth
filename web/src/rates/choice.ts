import { computed } from "vue";
import { useRoute, useRouter } from "vue-router";
import { store } from "@/workspace/store";
import { locale, t } from "@/lib/i18n";
import type { Option } from "@/ui/UiCombobox.vue";

// The currency a page shows its money in (the report, a category): the base
// one unless another is picked, kept in the address (?in=USD) so a link or
// Back shows the same; amounts in other currencies are estimated by the rates.
// Offered: the base currency and those of the own accounts.
export function useShownCurrency() {
  const route = useRoute();
  const router = useRouter();
  const base = computed(() => store.netWorthTotal?.currency ?? "");
  const shownIn = computed(() => {
    const asked = route.query.in;
    return typeof asked === "string" && asked ? asked : base.value;
  });
  const currencies = computed(() =>
    [
      ...new Set([
        base.value,
        ...store.accounts.filter((a) => !a.person_id && !a.archived_at).map((a) => a.currency),
      ]),
    ].filter(Boolean),
  );
  const setIn = (code: string) =>
    router.replace({ query: { ...route.query, in: code === base.value ? undefined : code } });
  return { base, shownIn, currencies, setIn };
}

const accountsIn = (code: string) =>
  store.accounts.filter((a) => a.currency === code && !a.archived_at).length;

// Currencies ordered as everywhere: the one with most accounts in use first.
export function mostAccountsFirst<T>(items: T[], currencyOf: (item: T) => string): T[] {
  return items.toSorted((x, y) => accountsIn(currencyOf(y)) - accountsIn(currencyOf(x)));
}

// The currency most accounts are in: amounts in it go without their code
// in lists (the sidebar, tables), the others keep it and so stand out.
export const mainCurrency = computed(
  () =>
    mostAccountsFirst(
      [...new Set(store.accounts.filter((a) => !a.archived_at).map((a) => a.currency))],
      (c) => c,
    )[0],
);

// Every currency to pick from, each with its name in the interface's
// language and found by either: those of the workspace's accounts first
// (most accounts first) with `first` before them, then the rest by code.
export function currencyOptions(first: string[] = []): Option[] {
  const names = new Intl.DisplayNames([locale.value], { type: "currency" });
  const option = (code: string, group: string) => ({
    value: code,
    label: code,
    hint: names.of(code) ?? code,
    group,
  });
  const used = mostAccountsFirst(
    [...new Set(store.accounts.filter((a) => !a.archived_at).map((a) => a.currency))],
    (c) => c,
  );
  const own = [...new Set([...first, ...used])].filter(Boolean);
  return [
    ...own.map((code) => option(code, t("currencies.yours"))),
    ...store.currencies
      .filter((c) => !own.includes(c.code))
      .map((c) => option(c.code, t("currencies.all"))),
  ];
}
