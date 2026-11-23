<script setup lang="ts">
import { computed, ref } from "vue";
import { dayText } from "@/composer/describe";
import { localDate, shiftDays } from "@/lib/dates";
import { t } from "@/lib/i18n";
import UiDatePicker from "./UiDatePicker.vue";
import UiMenu, { type MenuItem } from "./UiMenu.vue";

// A day picked from a short text menu: today and the week before it, `also`
// days (a payment's own day), and at the end "Другая дата…" opening the
// calendar by it. Days after `max` are not offered, nor taken from the
// calendar. A trigger of the caller's own look goes in the `trigger` slot
// (it gets the day's text), as in UiMenu.
defineOptions({ inheritAttrs: false });
const props = defineProps<{ also?: string[]; max?: string }>();
const model = defineModel<string>({ required: true });

const calendar = ref(false);
// A day from the calendar, no later than `max`.
const pick = (day: string) => (model.value = props.max && day > props.max ? props.max : day);
const items = computed<MenuItem[]>(() => [
  ...[
    ...new Set([
      ...Array.from({ length: 7 }, (_, i) => shiftDays(localDate(), -i)),
      ...(props.also ?? []),
    ]),
  ]
    .filter((day) => !props.max || day <= props.max)
    .toSorted()
    .toReversed()
    .map((day) => ({
      label: dayText(day),
      checked: day === model.value,
      select: () => (model.value = day),
    })),
  "separator",
  // After the menu has closed, or it takes the focus back from the calendar.
  { label: t("date.other"), select: () => setTimeout(() => (calendar.value = true)) },
]);
</script>

<template>
  <span class="ui-day-menu">
    <UiMenu :items="items" trigger="text" caret v-bind="$attrs">
      <template v-if="$slots.trigger" #trigger
        ><slot name="trigger" :text="dayText(model)"
      /></template>
      {{ dayText(model) }}
    </UiMenu>
    <UiDatePicker
      :model-value="model"
      v-model:open="calendar"
      @update:model-value="pick"
      icon
      class="ui-day-anchor"
      tabindex="-1"
    />
  </span>
</template>

<style scoped>
.ui-day-menu {
  position: relative;
  display: inline-flex;
  flex: none;
}
/* Only where the calendar opens from: unseen, not clicked. */
.ui-day-anchor {
  position: absolute;
  bottom: 0;
  left: 0;
  width: 1px;
  height: 100%;
  opacity: 0;
  pointer-events: none;
}
</style>
