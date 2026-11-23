import { computed } from "vue";
import { useRoute, useRouter } from "vue-router";

// Filters live in the address next to the period (?category=…&q=…), so a
// filtered list is a link. They look within the period, a month or all time
// (`usePeriod`); the sort order is not a filter.
export const FILTER_KEYS = ["category", "tag", "account", "type", "q"] as const;
export type FilterKey = (typeof FILTER_KEYS)[number];
export const TYPES = ["expense", "income", "transfer", "exchange", "debt"] as const;
export const SORTS = ["date", "amount_desc", "amount_asc"] as const;
export type Sort = (typeof SORTS)[number];

export function useFilters() {
  const route = useRoute();
  const router = useRouter();

  const read = (key: FilterKey | "sort") => {
    const value = route.query[key];
    return typeof value === "string" && value ? value : undefined;
  };
  // Unchanged filters stay the same object, so a change elsewhere in the
  // query (?settings=…) does not load the page again.
  const filters = computed<Record<FilterKey, string | undefined>>((before) => {
    const now = {
      category: read("category"),
      tag: read("tag"),
      account: read("account"),
      type: read("type"),
      q: read("q"),
    };
    return before && FILTER_KEYS.every((key) => now[key] === before[key]) ? before : now;
  });

  const sort = computed<Sort>(() => {
    const value = read("sort");
    return SORTS.find((s) => s === value) ?? "date";
  });

  const active = computed(() => Object.values(filters.value).some(Boolean));

  // The same filters as API parameters.
  const params = computed(() => ({
    category_id: filters.value.category,
    tag_id: filters.value.tag,
    account_id: filters.value.account,
    type: filters.value.type,
    q: filters.value.q,
  }));

  function set(key: FilterKey | "sort", value: string | null) {
    router.replace({ query: { ...route.query, [key]: value || undefined } });
  }

  function clear() {
    const query = { ...route.query };
    for (const key of FILTER_KEYS) delete query[key];
    router.replace({ query });
  }

  return { filters, active, params, sort, set, clear };
}
