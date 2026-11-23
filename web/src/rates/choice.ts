import { type Ref, computed } from "vue";
import { useRoute, useRouter } from "vue-router";
import { store } from "@/workspace/store";
import { locale, t } from "@/lib/i18n";
import type { Option } from "@/ui/UiCombobox.vue";

// A page's choice of all its money estimated in the base currency, beside
// one currency at a time.
export const ALL = "all";

// Pages that show one currency at a time (currencies are never added up):
// the first of `known` unless another is picked, kept in the address
// (?currency=USD) so a link or Back shows the same.
export function useCurrencyChoice(known: Ref<string[]>) {
  const route = useRoute();
  const router = useRouter();
  return computed({
    get: () => {
      const asked = route.query.currency;
      return typeof asked === "string" && known.value.includes(asked)
        ? asked
        : (known.value[0] ?? "");
    },
    set: (value: string) =>
      router.replace({
        query: { ...route.query, currency: value === known.value[0] ? undefined : value },
      }),
  });
}

// Pages telling money (the report, a category): all of it estimated in the
// base currency, or one currency's accounts at a time, kept in the address.
// All of it comes first when every currency has a rate (so by default),
// last when some have none: they would be left out of it. `shownIn` is the
// currency every figure is in; `allIn` is set when estimated; `all` is what
// the currency menu offers for it.
export function useMoneyView(currencies: Ref<string[]>) {
  const base = computed(() => store.netWorthTotal?.currency ?? "");
  const missing = computed(() => store.netWorthTotal?.missing ?? []);
  const choices = computed(() => {
    if (currencies.value.length < 2 || !base.value) return currencies.value;
    return missing.value.length ? [...currencies.value, ALL] : [ALL, ...currencies.value];
  });
  const chosen = useCurrencyChoice(choices);
  const allIn = computed(() => (chosen.value === ALL ? base.value : undefined));
  const shownIn = computed(() => allIn.value ?? chosen.value);
  const all = computed(() =>
    choices.value.includes(ALL) ? { base: base.value, missing: missing.value } : undefined,
  );
  return { chosen, allIn, shownIn, all };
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
