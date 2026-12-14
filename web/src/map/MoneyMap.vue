<script setup lang="ts">
import { PhCornersOut, PhMinus, PhPlus } from "@phosphor-icons/vue";
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from "vue";
import { useRouter } from "vue-router";
import { shownBalance } from "@/accounts/own";
import { t } from "@/lib/i18n";
import { money } from "@/lib/money/show";
import type { Column, Flow, MapNode } from "./flows";

// The money map on a canvas: income on the left, the accounts in the
// middle, expense on the right, people under income. A flow is a curve as
// thick as its share; a node lit by hovering shows its flows' amounts.
// Dragged or scrolled to move, pinched or ⌘-scrolled to zoom; a node opens
// its page. Laid out by itself: nothing to arrange or keep.
const props = defineProps<{
  nodes: MapNode[];
  flows: Flow[];
  // Each flow in one currency, by the rates (≈), to weigh them; null when
  // no rate.
  weights: (number | null)[];
  // A node's total in that currency, said on it.
  totals: Map<string, string>;
}>();

const router = useRouter();

const W = 200;
const H = 52;
const GAP = 12;
const COL_GAP = 200;
const HEAD = 32;
const MAX = 22;
const MIN = 1.5;

const COLS: { key: Column; x: number }[] = [
  { key: "income", x: 0 },
  { key: "accounts", x: 1 },
  { key: "expense", x: 2 },
];

type Placed = MapNode & { x: number; y: number; weight: number };

// The side of `a` that faces `b`; the right one in the same column.
const sideOf = (a: Placed, b: Placed) => (b.x < a.x ? "l" : "r");

const weightOf = (i: number) => props.weights[i] ?? 0;

const layout = computed(() => {
  const weight = new Map<string, number>();
  props.flows.forEach((f, i) => {
    for (const id of [f.from, f.to]) weight.set(id, (weight.get(id) ?? 0) + weightOf(i));
  });
  const placed = new Map<string, Placed>();
  const heads: { label: string; x: number; y: number }[] = [];
  const stack = (column: Column, x: number, top: number) => {
    const list = props.nodes
      .filter((n) => n.column === column)
      .toSorted((a, b) => (weight.get(b.id) ?? 0) - (weight.get(a.id) ?? 0));
    if (!list.length) return top;
    heads.push({ label: t(`map.${column}`), x, y: top });
    let y = top + HEAD;
    for (const n of list) {
      placed.set(n.id, { ...n, x, y, weight: weight.get(n.id) ?? 0 });
      y += H + GAP;
    }
    return y + GAP * 2;
  };
  for (const c of COLS) {
    const bottom = stack(c.key, c.x * (W + COL_GAP), 0);
    if (c.key === "income") stack("people", 0, bottom);
  }
  const all = [...placed.values()];
  const width = Math.max(...all.map((n) => n.x + W), W);
  const height = Math.max(...all.map((n) => n.y + H), H);
  return { placed, heads, width, height };
});

// Each flow leaves the side of its node that faces the other end and comes
// in on the near side of the other; flows on one side share it, ordered by
// where they go, so they do not cross at the node.
const curves = computed(() => {
  const { placed } = layout.value;
  const top = Math.max(...props.weights.map((w) => w ?? 0), 1);
  const thick = (i: number) => (props.weights[i] ? MIN + (MAX - MIN) * (weightOf(i) / top) : 1);

  type End = { i: number; other: Placed };
  const ports = new Map<string, End[]>();
  const port = (n: Placed, side: string, end: End) => {
    const key = `${n.id}:${side}`;
    ports.set(key, [...(ports.get(key) ?? []), end]);
  };
  props.flows.forEach((f, i) => {
    const a = placed.get(f.from);
    const b = placed.get(f.to);
    if (!a || !b) return;
    port(a, sideOf(a, b), { i, other: b });
    port(b, sideOf(b, a), { i, other: a });
  });
  const at = new Map<string, number>();
  for (const [key, ends] of ports) {
    ends.sort((p, q) => p.other.y - q.other.y || p.other.x - q.other.x);
    const n = placed.get(key.slice(0, key.lastIndexOf(":")))!;
    ends.forEach((e, k) => at.set(`${key}:${e.i}`, n.y + (H * (k + 1)) / (ends.length + 1)));
  }

  return props.flows.flatMap((f, i) => {
    const a = placed.get(f.from);
    const b = placed.get(f.to);
    if (!a || !b) return [];
    const sa = sideOf(a, b);
    const sb = sideOf(b, a);
    const x1 = sa === "r" ? a.x + W : a.x;
    const x2 = sb === "r" ? b.x + W : b.x;
    const y1 = at.get(`${a.id}:${sa}:${i}`)!;
    const y2 = at.get(`${b.id}:${sb}:${i}`)!;
    let d: string;
    if (a.x === b.x) {
      const bulge = 48 + Math.abs(y2 - y1) * 0.25;
      d = `M${x1},${y1} C${x1 + bulge},${y1} ${x2 + bulge},${y2} ${x2},${y2}`;
    } else {
      const mid = (x1 + x2) / 2;
      d = `M${x1},${y1} C${mid},${y1} ${mid},${y2} ${x2},${y2}`;
    }
    const kind = a.column === "income" ? "in" : b.column === "expense" ? "out" : "move";
    const label = money(f.amount, f.currency);
    return [
      {
        i,
        d,
        width: thick(i),
        kind,
        from: a.id,
        to: b.id,
        label,
        mid: { x: (x1 + x2) / 2 + (a.x === b.x ? 40 : 0), y: (y1 + y2) / 2 },
        title: `${a.name} → ${b.name}: ${label}`,
      },
    ];
  });
});

const lit = ref<string | null>(null);
const touches = (c: { from: string; to: string }) => lit.value === c.from || lit.value === c.to;
const near = computed(() => {
  if (!lit.value) return null;
  const ids = new Set([lit.value]);
  for (const c of curves.value) if (touches(c)) ids.add(c.from).add(c.to);
  return ids;
});

function caption(n: Placed) {
  if (n.account) return money(shownBalance(n.account), n.account.currency);
  return props.totals.get(n.id) ?? "";
}

// The view: where the world's corner is on screen and how large.
const view = ref<HTMLElement>();
const x = ref(0);
const y = ref(0);
const k = ref(1);

function fit() {
  const el = view.value;
  if (!el) return;
  const { width, height } = layout.value;
  const pad = 48;
  const s = Math.min((el.clientWidth - pad * 2) / width, (el.clientHeight - pad * 2) / height, 1);
  k.value = Math.max(s, 0.2);
  x.value = (el.clientWidth - width * k.value) / 2;
  y.value = Math.max(pad, (el.clientHeight - height * k.value) / 2);
}

function zoomAt(factor: number, cx: number, cy: number) {
  const next = Math.min(Math.max(k.value * factor, 0.2), 2.5);
  const f = next / k.value;
  x.value = cx - (cx - x.value) * f;
  y.value = cy - (cy - y.value) * f;
  k.value = next;
}
function zoomCenter(factor: number) {
  const el = view.value;
  if (el) zoomAt(factor, el.clientWidth / 2, el.clientHeight / 2);
}

function onWheel(e: WheelEvent) {
  const r = view.value!.getBoundingClientRect();
  if (e.ctrlKey || e.metaKey)
    zoomAt(Math.exp(-e.deltaY * 0.01), e.clientX - r.left, e.clientY - r.top);
  else {
    x.value -= e.deltaX;
    y.value -= e.deltaY;
  }
}

// Dragging anywhere moves the canvas; a drag over a node does not open it.
let drag: { sx: number; sy: number; x: number; y: number } | null = null;
const moved = ref(false);
const grabbing = ref(false);
function onDown(e: PointerEvent) {
  if (e.button !== 0) return;
  drag = { sx: e.clientX, sy: e.clientY, x: x.value, y: y.value };
  moved.value = false;
  window.addEventListener("pointermove", onMove);
  window.addEventListener("pointerup", onUp, { once: true });
}
function onMove(e: PointerEvent) {
  if (!drag) return;
  const dx = e.clientX - drag.sx;
  const dy = e.clientY - drag.sy;
  if (!moved.value && Math.hypot(dx, dy) < 4) return;
  moved.value = grabbing.value = true;
  x.value = drag.x + dx;
  y.value = drag.y + dy;
}
function onUp() {
  drag = null;
  grabbing.value = false;
  window.removeEventListener("pointermove", onMove);
}
function open(n: Placed) {
  if (moved.value || !n.to) return;
  router.push(n.to);
}

function onKey(e: KeyboardEvent) {
  const target = e.target as HTMLElement | null;
  if (target?.closest("input, textarea, [contenteditable], [role=dialog]")) return;
  if (e.metaKey || e.ctrlKey || e.altKey) return;
  if (e.key === "0") fit();
  else if (e.key === "=" || e.key === "+") zoomCenter(1.2);
  else if (e.key === "-") zoomCenter(1 / 1.2);
}

onMounted(() => {
  fit();
  window.addEventListener("keydown", onKey);
});
onUnmounted(() => {
  window.removeEventListener("keydown", onKey);
  onUp();
});
watch(
  () => [props.nodes, props.flows],
  () => nextTick(fit),
);

defineExpose({ fit });
</script>

<template>
  <div ref="view" class="map" :class="{ grabbing }" @wheel.prevent="onWheel" @pointerdown="onDown">
    <div
      class="world"
      :style="{ transform: `translate(${x}px, ${y}px) scale(${k})` }"
      @pointerleave="lit = null"
    >
      <svg
        class="flows"
        :width="layout.width + 200"
        :height="layout.height"
        :viewBox="`0 0 ${layout.width + 200} ${layout.height}`"
      >
        <path
          v-for="c in curves"
          :key="c.i"
          :d="c.d"
          :class="['flow', c.kind, { lit: lit && touches(c), dim: lit && !touches(c) }]"
          :stroke-width="c.width"
        >
          <title>{{ c.title }}</title>
        </path>
      </svg>

      <div
        v-for="h in layout.heads"
        :key="h.label"
        class="head"
        :style="{ left: `${h.x}px`, top: `${h.y}px` }"
      >
        {{ h.label }}
      </div>

      <div
        v-for="n in layout.placed.values()"
        :key="n.id"
        class="node"
        :class="[n.column, { link: n.to, dim: near && !near.has(n.id), lit: lit === n.id }]"
        :style="{ left: `${n.x}px`, top: `${n.y}px` }"
        :role="n.to ? 'link' : undefined"
        :tabindex="n.to ? 0 : undefined"
        @pointerenter="lit = n.id"
        @click="open(n)"
        @keydown.enter="n.to && router.push(n.to)"
      >
        <span class="name">{{ n.name }}</span>
        <span class="amount">{{ caption(n) }}</span>
      </div>

      <template v-if="lit">
        <span
          v-for="c in curves.filter(touches)"
          :key="`l${c.i}`"
          class="label"
          :style="{ left: `${c.mid.x}px`, top: `${c.mid.y}px` }"
        >
          {{ c.label }}
        </span>
      </template>
    </div>

    <div class="controls" @pointerdown.stop>
      <button
        v-tip="t('map.zoom_out')"
        class="ui-tool"
        :aria-label="t('map.zoom_out')"
        @click="zoomCenter(1 / 1.2)"
      >
        <PhMinus :size="16" />
      </button>
      <span class="zoom">{{ Math.round(k * 100) }}%</span>
      <button
        v-tip="t('map.zoom_in')"
        class="ui-tool"
        :aria-label="t('map.zoom_in')"
        @click="zoomCenter(1.2)"
      >
        <PhPlus :size="16" />
      </button>
      <button v-tip="t('map.fit')" class="ui-tool" :aria-label="t('map.fit')" @click="fit">
        <PhCornersOut :size="16" />
      </button>
    </div>
  </div>
</template>

<style scoped>
.map {
  position: relative;
  overflow: hidden;
  border-radius: var(--radius-lg);
  background-color: var(--tile);
  background-image: radial-gradient(var(--rule-strong) 1px, transparent 1px);
  background-size: 20px 20px;
  cursor: grab;
  touch-action: none;
  user-select: none;
}
.map.grabbing {
  cursor: grabbing;
}
.world {
  position: absolute;
  top: 0;
  left: 0;
  transform-origin: 0 0;
}
.flows {
  position: absolute;
  top: 0;
  left: 0;
  overflow: visible;
}
.flow {
  fill: none;
  stroke: var(--accent);
  stroke-opacity: 0.28;
  stroke-linecap: butt;
}
.flow.in {
  stroke: var(--income);
}
.flow.out {
  stroke: var(--danger);
}
.flow.lit {
  stroke-opacity: 0.6;
}
.flow.dim {
  stroke-opacity: 0.08;
}
.head {
  position: absolute;
  width: 200px;
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 500;
}
.node {
  position: absolute;
  display: flex;
  flex-direction: column;
  justify-content: center;
  width: 200px;
  height: 52px;
  padding: 0 var(--space-3);
  border-radius: var(--radius);
  background: var(--raised);
  box-shadow: var(--surface-shadow);
  line-height: 1.3;
}
.node.link {
  cursor: pointer;
}
.node.lit {
  box-shadow:
    0 0 0 1.5px var(--fg),
    var(--surface-shadow);
}
.node.dim {
  opacity: 0.45;
}
.node:focus-visible {
  outline: var(--ring-width) solid var(--ring);
  outline-offset: var(--ring-offset);
}
.name {
  overflow: hidden;
  font-weight: 500;
  white-space: nowrap;
  text-overflow: ellipsis;
}
.amount {
  color: var(--muted);
  font-size: var(--text-meta);
  font-variant-numeric: tabular-nums;
  white-space: nowrap;
}
.label {
  position: absolute;
  padding: 1px 6px;
  border-radius: 6px;
  background: var(--fg);
  color: var(--bg);
  font-size: var(--text-sm);
  font-variant-numeric: tabular-nums;
  white-space: nowrap;
  transform: translate(-50%, -50%);
  pointer-events: none;
}
.controls {
  position: absolute;
  right: var(--space-3);
  bottom: var(--space-3);
  display: flex;
  align-items: center;
  gap: 2px;
  padding: 4px;
  border-radius: calc(var(--btn-radius) + 4px);
  background: var(--raised);
  box-shadow: var(--surface-shadow);
  cursor: default;
}
.controls .ui-tool {
  width: var(--btn-h-sm);
  height: var(--btn-h-sm);
  padding: 0;
  background: transparent;
}
.controls .ui-tool:hover {
  background: var(--hover);
}
.zoom {
  min-width: 4ch;
  color: var(--muted);
  font-size: var(--text-sm);
  font-variant-numeric: tabular-nums;
  text-align: center;
}
</style>
