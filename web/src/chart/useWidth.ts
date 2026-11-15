import { onMounted, onUnmounted, type Ref, ref } from "vue";

// The width of a chart's box, kept as the page resizes: charts draw in pixels.
export function useWidth(box: Ref<HTMLElement | undefined>) {
  const width = ref(0);
  let observer: ResizeObserver | undefined;
  onMounted(() => {
    observer = new ResizeObserver(([entry]) => (width.value = entry?.contentRect.width ?? 0));
    if (box.value) observer.observe(box.value);
  });
  onUnmounted(() => observer?.disconnect());
  return width;
}
