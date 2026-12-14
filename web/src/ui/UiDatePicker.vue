<script setup lang="ts">
import { type DateValue, parseDate } from "@internationalized/date";
import { PhCalendarBlank, PhCaretLeft, PhCaretRight } from "@phosphor-icons/vue";
import {
  CalendarCell,
  CalendarCellTrigger,
  CalendarGrid,
  CalendarGridBody,
  CalendarGridHead,
  CalendarGridRow,
  CalendarHeadCell,
  CalendarHeader,
  CalendarHeading,
  CalendarNext,
  CalendarPrev,
  CalendarRoot,
  PopoverContent,
  PopoverPortal,
  PopoverRoot,
  PopoverTrigger,
} from "reka-ui";
import { computed, useAttrs } from "vue";
import { formatMonth, localDate, shiftDays } from "@/lib/dates";
import { capitalize, locale, t } from "@/lib/i18n";

// icon: the trigger is the calendar alone (the date is its title); withIcon:
// the calendar before the date; chip: a soft chip, under a form's fields.
// field: a form's field, filled as the others.
// min: no day before it is offered (the quick days included).
const props = defineProps<{
  field?: boolean;
  min?: string;
  disabled?: boolean;
  icon?: boolean;
  withIcon?: boolean;
  chip?: boolean;
}>();
const model = defineModel<string>({ required: true });
// Opened by its trigger, or from outside (a menu's "Change date").
const open = defineModel<boolean>("open", { default: false });
// class and style place it (they go on its root); the rest reach the button.
defineOptions({ inheritAttrs: false });
const attrs = useAttrs();
const own = computed(() => {
  const { class: _c, style: _s, ...rest } = attrs;
  return rest;
});

const today = () => localDate();
const label = computed(() => {
  if (model.value === today()) return capitalize(t("date.today_short"));
  if (model.value === shiftDays(today(), -1)) return capitalize(t("date.yesterday_short"));
  const [y = 0, m = 1, d = 1] = model.value.split("-").map(Number);
  const sameYear = y === new Date().getFullYear();
  return new Intl.DateTimeFormat(locale.value, {
    day: "numeric",
    month: "short",
    ...(sameYear ? {} : { year: "numeric" }),
  }).format(new Date(y, m - 1, d));
});

const calendarValue = computed({
  get: () => parseDate(model.value) as DateValue,
  set: (value: DateValue | undefined) => value && pick(value.toString()),
});

const minValue = computed(() => (props.min ? (parseDate(props.min) as DateValue) : undefined));
const quick = computed(() =>
  [
    { day: today(), label: capitalize(t("date.today_short")) },
    { day: shiftDays(today(), -1), label: capitalize(t("date.yesterday_short")) },
    { day: shiftDays(today(), -2), label: capitalize(t("date.before_yesterday")) },
  ].filter((q) => !props.min || q.day >= props.min),
);

function pick(date: string) {
  model.value = date;
  open.value = false;
}
</script>

<template>
  <span class="ui-date-picker" :class="attrs.class" :style="attrs.style">
    <PopoverRoot v-model:open="open">
      <PopoverTrigger
        v-bind="own"
        class="date-trigger"
        :class="{ icon: props.icon, chip: props.chip, field: props.field }"
        :disabled="props.disabled"
        v-tip="props.icon ? label : undefined"
      >
        <PhCalendarBlank v-if="props.icon || props.withIcon" />
        <template v-if="!props.icon">{{ label }}</template>
      </PopoverTrigger>
      <PopoverPortal>
        <!-- Shut by a click outside, Esc or a pick, not by focus moving: opened
           from a menu, the focus goes back to it as the calendar opens. -->
        <PopoverContent
          class="ui-popover ui-date-content"
          side="bottom"
          align="start"
          :side-offset="4"
          @focus-outside.prevent
        >
          <div v-if="quick.length" class="ui-date-quick">
            <button v-for="q in quick" :key="q.day" type="button" @click="pick(q.day)">
              {{ q.label }}
            </button>
          </div>
          <CalendarRoot
            v-slot="{ weekDays, grid }"
            v-model="calendarValue"
            :min-value="minValue"
            :locale="locale"
            :week-starts-on="1"
            fixed-weeks
            class="ui-calendar"
          >
            <CalendarHeader class="ui-calendar-header">
              <CalendarPrev class="ui-calendar-nav"><PhCaretLeft /></CalendarPrev>
              <CalendarHeading class="ui-calendar-heading">
                {{
                  formatMonth(grid[0]?.value.toString().slice(0, 7) ?? model.slice(0, 7), locale)
                }}
              </CalendarHeading>
              <CalendarNext class="ui-calendar-nav"><PhCaretRight /></CalendarNext>
            </CalendarHeader>
            <CalendarGrid
              v-for="month in grid"
              :key="month.value.toString()"
              class="ui-calendar-grid"
            >
              <CalendarGridHead>
                <CalendarGridRow>
                  <CalendarHeadCell v-for="day in weekDays" :key="day" class="ui-calendar-head">
                    {{ day }}
                  </CalendarHeadCell>
                </CalendarGridRow>
              </CalendarGridHead>
              <CalendarGridBody>
                <CalendarGridRow v-for="(week, i) in month.rows" :key="i">
                  <CalendarCell v-for="day in week" :key="day.toString()" :date="day">
                    <CalendarCellTrigger :day="day" :month="month.value" class="ui-calendar-day" />
                  </CalendarCell>
                </CalendarGridRow>
              </CalendarGridBody>
            </CalendarGrid>
          </CalendarRoot>
        </PopoverContent>
      </PopoverPortal>
    </PopoverRoot>
  </span>
</template>

<style scoped>
.ui-date-picker {
  display: inline-flex;
}
.date-trigger {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  padding: 2px var(--space-2);
  margin-left: calc(-1 * var(--space-2));
  border: 1px solid transparent;
  border-radius: var(--radius);
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
  white-space: nowrap;
}
.date-trigger:hover:not(:disabled),
.date-trigger[data-state="open"] {
  background: var(--field);
}
/* A soft chip without a frame: the day under a form's fields. */
.date-trigger.chip {
  margin: 0;
  padding: 2px var(--space-2);
  background: var(--hover);
  color: var(--muted);
}
.date-trigger.chip:hover:not(:disabled),
.date-trigger.chip[data-state="open"] {
  border-color: transparent;
  background: var(--hover-strong);
  color: var(--fg);
}
/* A form's field: filled, as tall as the others, the day from its left. */
.date-trigger.field {
  width: 100%;
  height: var(--control-h);
  margin: 0;
  padding: var(--field-pad-top, 0) var(--field-pad-x) 0;
  background: var(--field);
}
.date-trigger.field:hover:not(:disabled),
.date-trigger.field[data-state="open"] {
  background: var(--field-hover);
}
.date-trigger.icon {
  display: inline-grid;
  place-items: center;
  width: var(--control-h-sm);
  height: var(--control-h-sm);
  padding: 0;
  margin: 0;
  color: var(--muted);
}
.date-trigger.icon:hover {
  color: var(--fg);
  background: var(--hover);
}
.date-trigger:disabled {
  cursor: default;
}
</style>

<style>
/* Unscoped: content is portalled to body; its surface is styles/popover.css,
   the calendar inside styles/calendar.css, shared with the period switch.
   The quick days over it are soft chips. */
.ui-date-content {
  padding: var(--space-3);
}
.ui-date-quick {
  display: flex;
  gap: 6px;
  margin-bottom: var(--space-3);
}
.ui-date-quick button {
  display: inline-flex;
  align-items: center;
  height: 32px;
  padding: 0 var(--space-3);
  border: 0;
  border-radius: var(--radius);
  background: var(--hover);
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.ui-date-quick button:hover {
  background: var(--hover-strong);
}
</style>
