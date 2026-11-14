<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref } from "vue";
import { locale } from "@/i18n";
import UiMoney from "@/ui/UiMoney.vue";

// Net worth in one currency, month by month: a 2px line on hairline guides,
// the picked point marked (the last when none). A crosshair snaps to the
// nearest month under the pointer (or the arrow keys) and reads out its date
// and amount; a click (or Enter) picks that month.
const props = defineProps<{
  points: { on: string; value: string }[];
  currency: string;
  selected?: number | null;
  exponent: number;
}>();
const emit = defineEmits<{ select: [index: number] }>();

const HEIGHT = 160;
const PAD = { top: 14, right: 12, bottom: 24, left: 12 };

const box = ref<HTMLElement>();
const width = ref(0);
let observer: ResizeObserver | undefined;
onMounted(() => {
  observer = new ResizeObserver(([entry]) => (width.value = entry?.contentRect.width ?? 0));
  if (box.value) observer.observe(box.value);
});
onUnmounted(() => observer?.disconnect());

// Geometry only: the amounts shown are the strings, never these numbers.
const values = computed(() => props.points.map((p) => Number(p.value)));
const range = computed(() => {
  const low = Math.min(...values.value);
  const high = Math.max(...values.value);
  const pad = (high - low || Math.abs(high) || 1) * 0.12;
  return { low: low - pad, high: high + pad };
});
const x = (i: number) =>
  PAD.left +
  (props.points.length < 2
    ? (width.value - PAD.left - PAD.right) / 2
    : (i * (width.value - PAD.left - PAD.right)) / (props.points.length - 1));
const y = (v: number) =>
  PAD.top +
  ((range.value.high - v) * (HEIGHT - PAD.top - PAD.bottom)) / (range.value.high - range.value.low);

const line = computed(() =>
  values.value.map((v, i) => `${i ? "L" : "M"}${x(i).toFixed(1)},${y(v).toFixed(1)}`).join(""),
);

const compact = computed(
  () => new Intl.NumberFormat(locale.value, { notation: "compact", maximumFractionDigits: 1 }),
);
const guides = computed(() => {
  const { low, high } = range.value;
  return [0.15, 0.5, 0.85].map((f) => {
    const v = high - (high - low) * f;
    return { y: y(v), label: compact.value.format(v) };
  });
});

// "сент. 2026" at the ends and the turn of a year, "нояб." between.
function monthLabel(on: string, withYear: boolean) {
  const date = new Date(`${on}T00:00:00`);
  const month = new Intl.DateTimeFormat(locale.value, { month: "short" }).format(date);
  return withYear ? `${month} ${date.getFullYear()}` : month;
}
// The first and last months, and the turn of a year between.
const ticks = computed(() =>
  props.points
    .map((p, i) => ({ i, p }))
    .filter(({ i, p }) => i === 0 || i === props.points.length - 1 || p.on.slice(5, 7) === "01")
    .map(({ i, p }) => ({
      x: x(i),
      label: monthLabel(p.on, i === 0 || p.on.slice(5, 7) === "01"),
    })),
);

const active = ref<number | null>(null);
const marked = computed(() =>
  props.selected != null && props.selected >= 0 ? props.selected : props.points.length - 1,
);
function pick(event: PointerEvent) {
  const left = (event.currentTarget as SVGElement).getBoundingClientRect().left;
  const at = event.clientX - left;
  let best = 0;
  for (let i = 1; i < props.points.length; i++)
    if (Math.abs(x(i) - at) < Math.abs(x(best) - at)) best = i;
  active.value = best;
}
function step(by: number) {
  const last = props.points.length - 1;
  active.value = Math.min(last, Math.max(0, (active.value ?? last) + by));
}
const shown = computed(() => props.points[active.value ?? -1]);
const day = (on: string) =>
  new Intl.DateTimeFormat(locale.value, { day: "numeric", month: "long", year: "numeric" }).format(
    new Date(`${on}T00:00:00`),
  );
</script>

<template>
  <figure ref="box" class="trend">
    <svg
      v-if="width"
      :width="width"
      :height="HEIGHT"
      tabindex="0"
      role="img"
      :aria-label="currency"
      @pointermove="pick"
      @pointerleave="active = null"
      @keydown.left.prevent="step(-1)"
      @keydown.right.prevent="step(1)"
      @keydown.enter.prevent="active !== null && emit('select', active)"
      @click="active !== null && emit('select', active)"
      @blur="active = null"
    >
      <g class="guides">
        <template v-for="g in guides" :key="g.y">
          <line :x1="PAD.left" :x2="width - PAD.right" :y1="g.y" :y2="g.y" />
          <text :x="PAD.left" :y="g.y - 4">{{ g.label }}</text>
        </template>
      </g>
      <g class="ticks">
        <text
          v-for="tick in ticks"
          :key="tick.x"
          :x="tick.x"
          :y="HEIGHT - 6"
          :text-anchor="tick.x < width / 2 ? 'start' : 'end'"
        >
          {{ tick.label }}
        </text>
      </g>
      <path :d="line" class="line" />
      <line
        v-if="marked < points.length - 1"
        class="crosshair"
        :x1="x(marked)"
        :x2="x(marked)"
        :y1="PAD.top"
        :y2="HEIGHT - PAD.bottom"
      />
      <circle :cx="x(marked)" :cy="y(values[marked] ?? 0)" r="4" class="dot" />
      <template v-if="active !== null">
        <line
          class="crosshair"
          :x1="x(active)"
          :x2="x(active)"
          :y1="PAD.top"
          :y2="HEIGHT - PAD.bottom"
        />
        <circle :cx="x(active)" :cy="y(values[active] ?? 0)" r="4" class="dot" />
      </template>
    </svg>
    <div
      v-if="shown && active !== null"
      class="tip"
      :style="{ left: `${x(active)}px`, top: `${PAD.top}px` }"
      :class="{ flip: x(active) > width / 2 }"
    >
      <UiMoney :value="shown.value" :currency="currency" :exponent="exponent" />
      <span>{{ day(shown.on) }}</span>
    </div>
  </figure>
</template>

<style scoped>
.trend {
  position: relative;
  margin: 0;
  min-width: 0;
}
svg {
  display: block;
  cursor: pointer;
  outline: none;
  touch-action: pan-y;
}
svg:focus-visible {
  outline: 2px solid var(--accent);
  outline-offset: 2px;
  border-radius: var(--radius);
}
.guides line {
  stroke: var(--rule);
  stroke-width: 1;
}
text {
  fill: var(--muted);
  font-size: 11px;
  font-variant-numeric: tabular-nums;
}
.line {
  fill: none;
  stroke: var(--accent);
  stroke-width: 2;
  stroke-linejoin: round;
  stroke-linecap: round;
}
.dot {
  fill: var(--accent);
  stroke: var(--bg);
  stroke-width: 2;
}
.crosshair {
  stroke: var(--rule-strong);
  stroke-width: 1;
}
.tip {
  position: absolute;
  display: flex;
  flex-direction: column;
  gap: 2px;
  padding: var(--space-1) var(--space-2);
  translate: 8px 0;
  border: 1px solid var(--rule-strong);
  border-radius: var(--radius);
  background: var(--bg);
  font-size: var(--text-sm);
  white-space: nowrap;
  pointer-events: none;
}
.tip.flip {
  translate: calc(-100% - 8px) 0;
}
.tip :deep(.money) {
  font-weight: 600;
}
.tip span {
  color: var(--muted);
}
</style>
