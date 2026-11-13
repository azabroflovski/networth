<script setup lang="ts">
import { parseDate } from "@internationalized/date";
import { PhCaretDown, PhCaretLeft, PhCaretRight } from "@phosphor-icons/vue";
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
import { formatMonth, localDate, shiftMonth } from "@/dates";
import { locale, t } from "@/i18n";
import { type Preset, periodLabel, preset, usePeriod, wholeMonth } from "@/period";

// The period of a list: arrows step by its own length (a day, a week, a
// month), the label opens ready periods beside a calendar for any day or
// days, and all time where the list allows it. `months` keeps it to whole
// months (a report: its limits are monthly), picked from a year's grid.
const props = defineProps<{ allowAllTime?: boolean; months?: boolean }>();

const { period, allTime, month, set, setAllTime, setMonth, shift } = usePeriod();
const open = ref(false);
const today = localDate();

const label = computed(() => {
  if (props.months) return formatMonth(month.value, locale.value);
  if (!period.value) return t("period.all_time");
  return periodLabel(period.value, locale.value, today);
});

const step = (direction: 1 | -1) =>
  props.months ? setMonth(shiftMonth(month.value, direction)) : shift(direction);

// Ready periods; the one on screen is marked.
const presets: Preset[] = [
  "today",
  "yesterday",
  "this_week",
  "last_week",
  "this_month",
  "last_month",
];
const isOn = (name: Preset) => {
  const p = preset(name, today);
  return period.value?.from === p.from && period.value.to === p.to;
};

function choose(name: Preset) {
  set(preset(name, today));
  open.value = false;
}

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

// A year's months, for `months`.
const year = ref(Number(month.value.slice(0, 4)));
watch(open, (value) => value && (year.value = Number(month.value.slice(0, 4))));
const yearMonths = computed(() =>
  Array.from({ length: 12 }, (_, i) => {
    const value = `${year.value}-${String(i + 1).padStart(2, "0")}`;
    const name = new Intl.DateTimeFormat(locale.value, { month: "short" }).format(
      new Date(year.value, i, 1),
    );
    return { value, name: name.replace(".", "") };
  }),
);

function pickMonth(value: string) {
  setMonth(value);
  open.value = false;
}

const showsArrows = computed(() => props.months || !allTime.value);
const onMonth = computed(() => (props.months ? month.value : wholeMonth(period.value)));
</script>

<template>
  <div class="period">
    <button
      v-if="showsArrows"
      type="button"
      class="step"
      v-tip="t('period.previous')"
      @click="step(-1)"
    >
      <PhCaretLeft />
    </button>
    <PopoverRoot v-model:open="open">
      <PopoverTrigger class="label">
        {{ label }}
        <PhCaretDown class="caret" />
      </PopoverTrigger>
      <PopoverPortal>
        <PopoverContent
          class="ui-period-content"
          :class="{ months }"
          side="bottom"
          align="start"
          :side-offset="4"
        >
          <template v-if="months">
            <div class="ui-period-head">
              <button type="button" class="ui-period-nav" @click="year--"><PhCaretLeft /></button>
              <span>{{ year }}</span>
              <button type="button" class="ui-period-nav" @click="year++"><PhCaretRight /></button>
            </div>
            <div class="ui-period-months">
              <button
                v-for="m in yearMonths"
                :key="m.value"
                type="button"
                :class="{ on: m.value === onMonth, now: m.value === today.slice(0, 7) }"
                @click="pickMonth(m.value)"
              >
                {{ m.name }}
              </button>
            </div>
          </template>

          <template v-else>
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
                  {{ formatMonth(grid[0]?.value.toString().slice(0, 7) ?? month, locale) }}
                </RangeCalendarHeading>
                <RangeCalendarNext class="ui-calendar-nav"><PhCaretRight /></RangeCalendarNext>
              </RangeCalendarHeader>
              <RangeCalendarGrid
                v-for="m in grid"
                :key="m.value.toString()"
                class="ui-calendar-grid"
              >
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
          </template>
        </PopoverContent>
      </PopoverPortal>
    </PopoverRoot>
    <button v-if="showsArrows" type="button" class="step" v-tip="t('period.next')" @click="step(1)">
      <PhCaretRight />
    </button>
  </div>
</template>

<style scoped>
.period {
  display: inline-flex;
  align-items: center;
  height: var(--control-h);
  border: 1px solid var(--rule-strong);
  border-radius: var(--radius);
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
  min-width: 156px;
  padding: 0 var(--space-2);
  font-weight: 500;
  white-space: nowrap;
}
.step:hover,
.label:hover,
.label[data-state="open"] {
  background: var(--hover);
}
.caret {
  width: 12px;
  height: 12px;
  color: var(--muted);
}
</style>

<style>
/* Unscoped: content is portalled to body. Calendar cells share the date
   picker's look (.ui-calendar-*). */
.ui-period-content {
  z-index: 30;
  display: flex;
  gap: var(--space-3);
  padding: var(--space-3);
  border: 1px solid var(--rule-strong);
  border-radius: var(--radius);
  background: var(--bg);
  color: var(--fg);
}
.ui-period-content.months {
  display: block;
  width: 240px;
}
.ui-period-presets {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 140px;
  padding-right: var(--space-3);
  border-right: 1px solid var(--rule);
}
.ui-period-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: var(--space-2);
  font-weight: 500;
}
.ui-period-nav,
.ui-period-months button,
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
.ui-period-nav {
  display: inline-grid;
  place-items: center;
  width: 28px;
  height: 28px;
}
.ui-period-months {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 2px;
}
.ui-period-months button {
  padding: var(--space-1) 0;
}
.ui-period-months button.now {
  color: var(--accent);
}
.ui-period-nav:hover,
.ui-period-months button:hover,
.ui-period-presets button:hover {
  background: var(--hover);
}
.ui-period-months button.on,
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
