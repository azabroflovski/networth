import { onBeforeUnmount, onMounted, ref, watch } from "vue";
import { localDate } from "@/lib/dates";
import { locale } from "@/lib/i18n";

// A month as the feed names it: "Ноябрь", with the year when it is not this
// one: "Октябрь 2025" (no "г.": the parts, not the whole format). Without
// `year` the month alone, where the year is said apart.
export function monthName(month: string, year = month.slice(0, 4) !== localDate().slice(0, 4)) {
  const [y = 0, m = 1] = month.split("-").map(Number);
  const parts = new Intl.DateTimeFormat(locale.value, {
    month: "long",
    ...(year ? { year: "numeric" } : {}),
  }).formatToParts(new Date(y, m - 1, 1));
  const text = parts
    .filter((p) => p.type === "month" || p.type === "year")
    .map((p) => p.value)
    .join(" ");
  return text.charAt(0).toUpperCase() + text.slice(1);
}

// Where the reader is in a feed: `reading` once a month's heading is stuck
// at the page's top; `current`, the month of the last one stuck, else
// `first`, the feed's first month.
export function useShownMonth(first: () => string | undefined) {
  const current = ref<string | undefined>(first());
  const reading = ref(false);
  let frame = 0;
  function track() {
    cancelAnimationFrame(frame);
    frame = requestAnimationFrame(() => {
      const top = matchMedia("(max-width: 899px)").matches ? 48 : 0;
      const past = [...document.querySelectorAll<HTMLElement>(".month[data-month]")].filter(
        (h) => h.getBoundingClientRect().top <= top + 1,
      );
      reading.value = past.length > 0;
      current.value = past.at(-1)?.dataset.month ?? first();
    });
  }
  onMounted(() => {
    window.addEventListener("scroll", track, { passive: true });
    track();
  });
  onBeforeUnmount(() => {
    window.removeEventListener("scroll", track);
    cancelAnimationFrame(frame);
  });
  watch(first, track);
  return { current, reading };
}
