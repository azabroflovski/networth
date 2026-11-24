<script setup lang="ts">
import { computed, ref } from "vue";
import ChartTip from "@/chart/ChartTip.vue";
import { useWidth } from "@/chart/useWidth";
import { formatDate, formatMonthShort } from "@/lib/dates";
import { locale } from "@/lib/i18n";
import { money } from "@/lib/money/show";
import UiMoney from "@/ui/UiMoney.vue";

// Net worth in one currency, month by month: a 2px line on hairline guides,
// the picked point marked (the last when none). A crosshair snaps to the
// nearest month under the pointer (or the arrow keys) and reads out its date
// and amount; a click (or Enter) picks that month.
const props = defineProps<{
  points: { on: string; value: string }[];
  currency: string;
  selected?: number | null;
  // Its points are estimates (by the rates): no zero fraction.
  whole?: boolean;
}>();
const emit = defineEmits<{ select: [index: number] }>();

const HEIGHT = 200;
const PAD = { top: 14, right: 12, bottom: 24, left: 12 };

const box = ref<HTMLElement>();
const width = useWidth(box);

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

const axis = { format: "compact", code: false } as const;
const guides = computed(() => {
  const { low, high } = range.value;
  return [0.15, 0.5, 0.85].map((f) => {
    const v = high - (high - low) * f;
    // Whole units, short, whatever the user's format: a label, not an amount.
    return { y: y(v), label: money(Math.round(v).toString(), props.currency, axis) };
  });
});

// "сент. 2026" at the ends and the turn of a year, "нояб." between.
const monthLabel = (on: string, withYear: boolean) =>
  formatMonthShort(on.slice(0, 7), locale.value, withYear);
// Every month that fits, every second or third when they are many or the
// chart narrow, counted back from the last; over two years, the years at
// their Januaries instead. The ends come first; a label that would touch
// one already placed is left out. The year at the first and at January.
// Widths are estimated from the text (labels are short).
const CHAR = 6.5;
const ticks = computed(() => {
  const last = props.points.length - 1;
  const slot = last > 0 ? x(1) - x(0) : width.value;
  const every = Math.max(1, Math.ceil(48 / slot));
  // Over two years months say little: the years at their Januaries.
  const long = last > 24;
  const tick = (i: number) => {
    const on = props.points[i]!.on;
    const january = on.slice(5, 7) === "01";
    const label =
      long && january && i !== 0 && i !== last
        ? on.slice(0, 4)
        : monthLabel(on, i === 0 || january);
    const w = label.length * CHAR;
    const anchor = i === 0 ? "start" : i === last ? "end" : "middle";
    const left = anchor === "start" ? x(i) : anchor === "end" ? x(i) - w : x(i) - w / 2;
    return { i, x: x(i), anchor, label, left, right: left + w };
  };
  const placed = [tick(last), ...(last > 0 ? [tick(0)] : [])];
  const candidates = long
    ? props.points.flatMap((p, i) => (p.on.slice(5, 7) === "01" && i > 0 && i < last ? [i] : []))
    : Array.from({ length: Math.ceil(last / every) }, (_, k) => last - (k + 1) * every).filter(
        (i) => i > 0,
      );
  for (const i of candidates) {
    const t = tick(i);
    if (placed.every((p) => t.right + 16 <= p.left || t.left >= p.right + 16)) placed.push(t);
  }
  return placed;
});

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
const day = (on: string) => formatDate(on, locale.value);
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
          :text-anchor="tick.anchor"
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
    <ChartTip v-if="shown && active !== null" :x="x(active)" :width="width" :top="PAD.top">
      <UiMoney :value="shown.value" :currency="currency" :whole="whole" />
      <span>{{ day(shown.on) }}</span>
    </ChartTip>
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
  font-size: var(--text-xs);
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
</style>
