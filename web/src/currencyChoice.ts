import { type Ref, computed } from "vue";
import { useRoute, useRouter } from "vue-router";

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
