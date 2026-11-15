<script setup lang="ts">
import { computed, ref } from "vue";
import ChartTip from "@/chart/ChartTip.vue";
import { useWidth } from "@/chart/useWidth";
import { formatMonthShort, formatMonthYear } from "@/dates";
import { locale, t } from "@/i18n";
import UiMoney from "@/ui/UiMoney.vue";
import type { Month } from "./story";

// What went through a category month by month: a bar a month from one
// baseline, the limit then as a short rule across it, the current month a
// lighter bar (not over yet). Hovering (or the arrow keys) reads a month out.
const props = defineProps<{ months: Month[]; currency: string; exponent: number }>();

const HEIGHT = 200;
const PAD = { top: 22, bottom: 24 };
const BAR = 24;

const box = ref<HTMLElement>();
const width = useWidth(box);

// Geometry only: the amounts shown are the strings.
const top = computed(() =>
  Math.max(1, ...props.months.flatMap((m) => [Number(m.total), Number(m.limit ?? 0)])),
);
const slot = computed(() => width.value / Math.max(1, props.months.length));
const center = (i: number) => slot.value * i + slot.value / 2;
const y = (v: number) => PAD.top + (1 - v / top.value) * (HEIGHT - PAD.top - PAD.bottom);
const base = HEIGHT - PAD.bottom;

// A bar with its data end rounded and its foot square on the baseline.
function bar(i: number, value: number) {
  const x = center(i) - BAR / 2;
  const h = Math.max(0, base - y(value));
  const r = Math.min(4, h);
  return `M${x},${base}V${base - h + r}Q${x},${base - h} ${x + r},${base - h}H${x + BAR - r}Q${x + BAR},${base - h} ${x + BAR},${base - h + r}V${base}Z`;
}

const label = (month: string) => formatMonthShort(month, locale.value);
const name = (month: string) => formatMonthYear(month, locale.value);

// The limit named once, at the end of its last rule.
const lastLimit = computed(() => {
  const i = props.months.findLastIndex((m) => m.limit);
  return i < 0 ? null : { i, limit: props.months[i]!.limit! };
});
// Beside the rule's end when there is room, above the rule when not.
const limitLabel = computed(() => {
  if (!lastLimit.value) return null;
  const { i, limit } = lastLimit.value;
  const x = center(i) + BAR / 2 + 10;
  const ly = y(Number(limit));
  return width.value - x >= 80
    ? { x, y: ly + 4, anchor: "start" }
    : { x: center(i), y: ly - 8, anchor: "middle" };
});
const compact = computed(
  () => new Intl.NumberFormat(locale.value, { notation: "compact", maximumFractionDigits: 1 }),
);

const active = ref<number | null>(null);
function step(by: number) {
  const last = props.months.length - 1;
  active.value = Math.min(last, Math.max(0, (active.value ?? last) + by));
}
const shown = computed(() => props.months[active.value ?? -1]);
</script>

<template>
  <figure ref="box" class="bars">
    <svg
      v-if="width"
      :width="width"
      :height="HEIGHT"
      tabindex="0"
      role="img"
      :aria-label="currency"
      @keydown.left.prevent="step(-1)"
      @keydown.right.prevent="step(1)"
      @blur="active = null"
      @pointerleave="active = null"
    >
      <line class="base" x1="0" :x2="width" :y1="base" :y2="base" />
      <text
        v-if="lastLimit && limitLabel"
        class="limit-label"
        :x="limitLabel.x"
        :y="limitLabel.y"
        :text-anchor="limitLabel.anchor"
      >
        {{ t("category.limit_of") }} {{ compact.format(Number(lastLimit.limit)) }}
      </text>
      <g v-for="(m, i) in months" :key="m.month" @pointerenter="active = i">
        <!-- The hit area is the whole slot, not the painted bar. -->
        <rect class="hit" :x="slot * i" y="0" :width="slot" :height="HEIGHT" />
        <path
          :d="bar(i, Number(m.total))"
          class="bar"
          :class="{ now: i === months.length - 1, on: active === i }"
        />
        <line
          v-if="m.limit"
          class="limit"
          :x1="center(i) - BAR / 2 - 6"
          :x2="center(i) + BAR / 2 + 6"
          :y1="y(Number(m.limit))"
          :y2="y(Number(m.limit))"
        />
        <text :x="center(i)" :y="HEIGHT - 6" text-anchor="middle">{{ label(m.month) }}</text>
      </g>
    </svg>
    <ChartTip v-if="shown && active !== null" :x="center(active)" :width="width" :gap="20">
      <UiMoney :value="shown.total" :currency="currency" :exponent="exponent" />
      <span v-if="shown.limit">
        {{ t("category.limit_of") }}
        <UiMoney :value="shown.limit" :currency="currency" :exponent="exponent" hide-code />
      </span>
      <span>{{ name(shown.month) }}</span>
    </ChartTip>
  </figure>
</template>

<style scoped>
.bars {
  position: relative;
  margin: 0;
  min-width: 0;
}
svg {
  display: block;
  outline: none;
}
svg:focus-visible {
  outline: 2px solid var(--accent);
  outline-offset: 2px;
  border-radius: var(--radius);
}
.hit {
  fill: transparent;
}
.base {
  stroke: var(--rule);
  stroke-width: 1;
}
.bar {
  fill: var(--accent);
}
.bar.now {
  fill: color-mix(in srgb, var(--accent) 45%, transparent);
}
.bar.on {
  fill: color-mix(in srgb, var(--accent) 80%, var(--fg));
}
.limit {
  stroke: var(--fg);
  stroke-width: 2;
  stroke-linecap: round;
}
text {
  fill: var(--muted);
  font-size: var(--text-xs);
}
.limit-label {
  fill: var(--fg);
}
</style>
