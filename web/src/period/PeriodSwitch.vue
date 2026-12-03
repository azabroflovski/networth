<script setup lang="ts">
import { parseDate } from "@internationalized/date";
import { PhCaretDown, PhCaretLeft, PhCaretRight, PhX } from "@phosphor-icons/vue";
import {
  type DateRange,
  PopoverContent,
  PopoverPortal,
  PopoverRoot,
  PopoverTrigger,
  RangeCalendarCell,
  RangeCalendarCellTrigger,
  RangeCalendarGrid,
  RangeCalendarGridBody,
  RangeCalendarGridHead,
  RangeCalendarGridRow,
  RangeCalendarHeadCell,
  RangeCalendarHeader,
  RangeCalendarHeading,
  RangeCalendarNext,
  RangeCalendarPrev,
  RangeCalendarRoot,
} from "reka-ui";
import { computed, ref, watch } from "vue";
import { useRoute } from "vue-router";
import { formatMonth, localDate } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { type Preset, periodLabel, preset, usePeriod } from "./period";

// The period of a list or a report, as a soft chip: arrows step by its own
// length (a day, a week, a month, a year), the label opens ready periods
// beside a calendar for any day or days, and all time where the page allows
// it. `clearable`: a period is a filter there (the operations' feed); its
// cross takes it off. `feed`: no period in the address is all time there
// (the feed), not this month.
const props = defineProps<{ allowAllTime?: boolean; clearable?: boolean; feed?: boolean }>();
const emit = defineEmits<{ clear: [] }>();

const route = useRoute();
const shared = usePeriod();
const { set, setAllTime, shift } = shared;
const chosen = computed(
  () => typeof route.query.from === "string" && typeof route.query.to === "string",
);
const allTime = computed(() => shared.allTime.value || (props.feed && !chosen.value));
const period = computed(() => (allTime.value ? null : shared.period.value));
const open = ref(false);
const today = localDate();

// Nothing chosen in the feed is "Период", like a filter before a choice:
// everything, all time.
const label = computed(() =>
  period.value
    ? periodLabel(period.value, locale.value, today)
    : props.feed
      ? t("filter.period")
      : t("period.all_time"),
);

// Ready periods; the one on screen is marked.
const presets: Preset[] = [
  "today",
  "yesterday",
  "this_week",
  "last_week",
  "this_month",
  "last_month",
  "this_year",
  "last_year",
];
const isOn = (name: Preset) => {
  const p = preset(name, today);
  return period.value?.from === p.from && period.value.to === p.to;
};

function choose(name: Preset) {
  set(preset(name, today));
  open.value = false;
}

// Opened from elsewhere ("Выбрать даты…" in the filters' menu).
defineExpose({ pick: () => (open.value = true) });

function chooseAll() {
  setAllTime();
  open.value = false;
}

// The calendar: two clicks make a range, one day picked twice is that day.
const range = ref<DateRange>();
watch(
  open,
  (value) => {
    if (!value) return;
    range.value = period.value
      ? { start: parseDate(period.value.from), end: parseDate(period.value.to) }
      : undefined;
  },
  { immediate: true },
);

watch(range, (value) => {
  if (!open.value || !value?.start || !value.end) return;
  const next = { from: value.start.toString(), to: value.end.toString() };
  const current = period.value;
  if (current && next.from === current.from && next.to === current.to) return;
  set(next);
  open.value = false;
});
</script>

<template>
  <div class="period">
    <button
      v-if="!allTime"
      type="button"
      class="step"
      v-tip="t('period.previous')"
      @click="shift(-1)"
    >
      <PhCaretLeft />
    </button>
    <PopoverRoot v-model:open="open">
      <PopoverTrigger class="label" :class="{ idle: !period }">
        {{ label }}
        <PhCaretDown class="caret" />
      </PopoverTrigger>
      <PopoverPortal>
        <PopoverContent class="ui-period-content" side="bottom" align="start" :side-offset="4">
          <div class="ui-period-presets">
            <button
              v-for="name in presets"
              :key="name"
              type="button"
              :class="{ on: isOn(name) }"
              @click="choose(name)"
            >
              {{ t(`period.${name}`) }}
            </button>
            <button
              v-if="allowAllTime"
              type="button"
              class="ui-period-all"
              :class="{ on: allTime }"
              @click="chooseAll"
            >
              {{ t("period.all_time") }}
            </button>
          </div>
          <RangeCalendarRoot
            v-slot="{ weekDays, grid }"
            v-model="range"
            :locale="locale"
            :week-starts-on="1"
            fixed-weeks
            class="ui-calendar"
          >
            <RangeCalendarHeader class="ui-calendar-header">
              <RangeCalendarPrev class="ui-calendar-nav"><PhCaretLeft /></RangeCalendarPrev>
              <RangeCalendarHeading class="ui-calendar-heading">
                {{
                  formatMonth(grid[0]?.value.toString().slice(0, 7) ?? today.slice(0, 7), locale)
                }}
              </RangeCalendarHeading>
              <RangeCalendarNext class="ui-calendar-nav"><PhCaretRight /></RangeCalendarNext>
            </RangeCalendarHeader>
            <RangeCalendarGrid v-for="m in grid" :key="m.value.toString()" class="ui-calendar-grid">
              <RangeCalendarGridHead>
                <RangeCalendarGridRow>
                  <RangeCalendarHeadCell
                    v-for="day in weekDays"
                    :key="day"
                    class="ui-calendar-head"
                  >
                    {{ day }}
                  </RangeCalendarHeadCell>
                </RangeCalendarGridRow>
              </RangeCalendarGridHead>
              <RangeCalendarGridBody>
                <RangeCalendarGridRow v-for="(week, i) in m.rows" :key="i">
                  <RangeCalendarCell v-for="day in week" :key="day.toString()" :date="day">
                    <RangeCalendarCellTrigger
                      :day="day"
                      :month="m.value"
                      class="ui-calendar-day ui-range-day"
                    />
                  </RangeCalendarCell>
                </RangeCalendarGridRow>
              </RangeCalendarGridBody>
            </RangeCalendarGrid>
          </RangeCalendarRoot>
        </PopoverContent>
      </PopoverPortal>
    </PopoverRoot>
    <button v-if="!allTime" type="button" class="step" v-tip="t('period.next')" @click="shift(1)">
      <PhCaretRight />
    </button>
    <button
      v-if="clearable"
      type="button"
      class="step clear"
      :aria-label="t('filter.remove')"
      v-tip="t('filter.remove')"
      @click="emit('clear')"
    >
      <PhX />
    </button>
  </div>
</template>

<style scoped>
.period {
  display: inline-flex;
  flex: none;
  align-items: center;
  height: 36px;
  overflow: hidden;
  border-radius: var(--radius);
  background: var(--tile);
}
.step,
.label {
  display: inline-flex;
  align-items: center;
  height: 100%;
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.step {
  padding: 0 var(--space-2);
  color: var(--muted);
}
/* Wide enough for a month, a week or days of one year, so stepping with the
   arrows keeps them, and the filters after, in place. */
.label {
  justify-content: center;
  gap: var(--space-1);
  min-width: 132px;
  padding: 0 var(--space-2);
  font-weight: 500;
  white-space: nowrap;
}
/* Nothing chosen: a chip like the filters beside it, not a period's width. */
.label.idle {
  min-width: 0;
  padding: 0 var(--space-3);
  color: var(--secondary);
  font-weight: 400;
}
.step:hover,
.label:hover,
.label[data-state="open"] {
  background: var(--tile-hover);
}
.step svg {
  width: 14px;
  height: 14px;
}
.clear {
  padding-left: var(--space-1);
}
.caret {
  width: 12px;
  height: 12px;
  color: var(--muted);
}
</style>

<style>
/* Unscoped: content is portalled to body. The calendar's look is
   styles/calendar.css. */
.ui-period-content {
  z-index: 30;
  display: flex;
  gap: var(--space-3);
  padding: var(--space-3);
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  box-shadow: var(--surface-shadow);
}
.ui-period-presets {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 140px;
  padding-right: var(--space-3);
  border-right: 1px solid var(--rule);
}
.ui-period-presets button {
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.ui-period-presets button {
  padding: var(--space-1) var(--space-2);
  text-align: left;
}
.ui-period-presets .ui-period-all {
  margin-top: auto;
}
.ui-period-presets button:hover {
  background: var(--hover);
}
.ui-period-presets button.on {
  background: var(--accent);
  color: var(--accent-fg);
}
/* The days between the ends of a range. */
.ui-range-day[data-highlighted],
.ui-range-day[data-selected]:not([data-selection-start]):not([data-selection-end]) {
  border-radius: 0;
  background: var(--hover-strong);
  color: var(--fg);
}
</style>
