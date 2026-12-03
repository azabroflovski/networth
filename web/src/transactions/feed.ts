import { computed, onBeforeUnmount, ref, useTemplateRef, watch } from "vue";
import { useRoute } from "vue-router";
import { failedToLoad } from "@/app/notice";
import { usePeriod } from "@/period/period";
import { store } from "@/workspace/store";
import { loadMoreTransactions } from "@/workspace/transactionList";

// A list of operations as a feed, newest first, the next part loaded as its
// end (the page's element with ref="feed-end", after it) comes into view. A period is a filter:
// one in the address (chosen, a link to a day, a report's month) shows only
// it, whole (`explicit`); else the feed spans all time. `range`: what to
// load.
export function useFeed() {
  const route = useRoute();
  const { period } = usePeriod();
  const explicit = computed(
    () => typeof route.query.from === "string" && typeof route.query.to === "string",
  );
  const range = computed(() => (explicit.value && period.value ? period.value : {}));

  const end = useTemplateRef<HTMLElement>("feed-end");
  const more = ref(false);
  const observer = new IntersectionObserver(
    async ([seen]) => {
      if (!seen?.isIntersecting || !store.nextCursor || more.value) return;
      more.value = true;
      await loadMoreTransactions().catch(failedToLoad);
      more.value = false;
    },
    { rootMargin: "600px" },
  );
  watch(end, (el, before) => {
    if (before) observer.unobserve(before);
    if (el) observer.observe(el);
  });
  onBeforeUnmount(() => observer.disconnect());

  // Rows within the period chosen; the feed shows what is loaded.
  const within = (date: string) =>
    !explicit.value || !period.value || (period.value.from <= date && date <= period.value.to);

  return { explicit, range, within };
}
