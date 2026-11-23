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
import { computed } from "vue";
import { formatMonth, localDate, shiftDays } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";

// `icon` shows a calendar icon instead of the date (the date is its title).
// icon: the trigger is the calendar alone; withIcon: the calendar before the date.
const props = defineProps<{ disabled?: boolean; icon?: boolean; withIcon?: boolean }>();
const model = defineModel<string>({ required: true });
// Opened by its trigger, or from outside (a menu's "Change date").
const open = defineModel<boolean>("open", { default: false });
defineOptions({ inheritAttrs: false });

const today = () => localDate();
const label = computed(() => {
  if (model.value === today()) return t("date.today_short");
  if (model.value === shiftDays(today(), -1)) return t("date.yesterday_short");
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

function pick(date: string) {
  model.value = date;
  open.value = false;
}
</script>

<template>
  <PopoverRoot v-model:open="open">
    <PopoverTrigger
      v-bind="$attrs"
      class="date-trigger"
      :class="{ icon: props.icon }"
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
        class="ui-date-content"
        side="bottom"
        align="start"
        :side-offset="4"
        @focus-outside.prevent
      >
        <div class="ui-date-quick">
          <button type="button" @click="pick(today())">{{ t("date.today_short") }}</button>
          <button type="button" @click="pick(shiftDays(today(), -1))">
            {{ t("date.yesterday_short") }}
          </button>
          <button type="button" @click="pick(shiftDays(today(), -2))">
            {{ t("date.before_yesterday") }}
          </button>
        </div>
        <CalendarRoot
          v-slot="{ weekDays, grid }"
          v-model="calendarValue"
          :locale="locale"
          :week-starts-on="1"
          fixed-weeks
          class="ui-calendar"
        >
          <CalendarHeader class="ui-calendar-header">
            <CalendarPrev class="ui-calendar-nav"><PhCaretLeft /></CalendarPrev>
            <CalendarHeading class="ui-calendar-heading">
              {{ formatMonth(grid[0]?.value.toString().slice(0, 7) ?? model.slice(0, 7), locale) }}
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
</template>

<style scoped>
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
  border-color: var(--rule-strong);
}
.date-trigger.icon {
  display: inline-grid;
  place-items: center;
  width: 26px;
  height: 26px;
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
/* Unscoped: content is portalled to body. The calendar inside is styled
   in styles/calendar.css, shared with the period switch. */
.ui-date-content {
  z-index: 30;
  padding: var(--space-3);
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  font-size: var(--text);
  box-shadow: var(--surface-shadow);
}
.ui-date-quick {
  display: flex;
  gap: var(--space-1);
  margin-bottom: var(--space-2);
}
.ui-date-quick button {
  display: inline-flex;
  align-items: center;
  padding: var(--space-1) var(--space-2);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.ui-date-quick button:hover {
  background: var(--hover);
}
</style>
