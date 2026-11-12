import { computed } from "vue";
import { useRoute, useRouter } from "vue-router";
import { localDate, shiftMonth } from "@/dates";

export function useMonth() {
  const route = useRoute();
  const router = useRouter();

  const month = computed(() => {
    const value = route.query.month;
    return typeof value === "string" && /^\d{4}-\d{2}$/.test(value)
      ? value
      : localDate().slice(0, 7);
  });

  function shift(months: number) {
    router.replace({ query: { ...route.query, month: shiftMonth(month.value, months) } });
  }

  return { month, shift };
}
