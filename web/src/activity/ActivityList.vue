<script setup lang="ts">
import { computed } from "vue";
import type { ActivityEvent } from "@/api/types";
import { formatDay, localDate, shiftDays } from "@/dates";
import { locale, t } from "@/i18n";
import { eventDetails, eventTime, eventTitle } from "./describe";

// Events by the day they happened, newest first: when, who, what. `plain`:
// no links, the events are about what is already open.
const props = defineProps<{ events: ActivityEvent[]; plain?: boolean }>();

const days = computed(() => {
  const groups = new Map<string, ActivityEvent[]>();
  for (const event of props.events) {
    const day = localDate(new Date(event.inserted_at));
    groups.set(day, [...(groups.get(day) ?? []), event]);
  }
  return [...groups];
});

function dayLabel(date: string) {
  const text = formatDay(date, locale.value);
  if (date === localDate()) return t("date.today", { date: text });
  if (date === shiftDays(localDate(), -1)) return t("date.yesterday", { date: text });
  return text;
}

// An operation that is still there opens in the list.
const opens = (event: ActivityEvent) =>
  !props.plain && event.action.startsWith("transaction.") && event.action !== "transaction.deleted";
</script>

<template>
  <section v-for="[day, list] in days" :key="day" class="day">
    <h2>{{ dayLabel(day) }}</h2>
    <div v-for="event in list" :key="event.id" class="event">
      <span class="time">{{ eventTime(event.inserted_at) }}</span>
      <span class="actor">{{ event.actor.name }}</span>
      <div class="what">
        <RouterLink
          v-if="opens(event)"
          :to="{ name: 'operations', query: { op: event.subject_id } }"
          class="subject"
          >{{ eventTitle(event) }}</RouterLink
        >
        <span v-else>{{ eventTitle(event) }}</span>
        <span v-for="(line, i) in eventDetails(event)" :key="i" class="detail">{{ line }}</span>
      </div>
    </div>
  </section>
</template>

<style scoped>
.day + .day {
  margin-top: var(--space-5);
}
h2 {
  margin: 0;
  padding: 0 var(--space-2) var(--space-2);
  border-bottom: 1px solid var(--rule-strong);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 500;
}
.event {
  display: grid;
  grid-template-columns: 48px 120px minmax(0, 1fr);
  gap: var(--space-3);
  padding: var(--space-2);
  border-bottom: 1px solid var(--rule);
}
.time,
.actor,
.detail {
  color: var(--muted);
}
.time {
  font-size: var(--text-sm);
  font-variant-numeric: tabular-nums;
}
.actor {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.what {
  display: flex;
  flex-direction: column;
  min-width: 0;
}
.detail {
  font-size: var(--text-sm);
}
.subject {
  color: inherit;
  text-decoration: none;
}
.subject:hover {
  text-decoration: underline;
}
</style>
