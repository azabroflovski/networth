<script setup lang="ts">
import { computed, ref, watch } from "vue";
import type { ActivityEvent } from "@/api/types";
import { activityLog, exponentOf, store } from "@/data";
import { formatDay, localDate, shiftDays } from "@/dates";
import { has, locale, t } from "@/i18n";
import { formatAmount } from "@/money";
import { showError } from "@/notice";
import { session } from "@/session";
import UiButton from "@/ui/UiButton.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";

type Snapshot = Record<string, unknown>;
type Amount = { amount: string; currency: string; account_name?: string };
type Line = { amount: string; currency: string; category_id: string | null };

const events = ref<ActivityEvent[]>([]);
const cursor = ref<string | null>(null);
const loading = ref(false);

async function load(more = false) {
  loading.value = true;
  try {
    const page = await activityLog(more ? (cursor.value ?? undefined) : undefined);
    events.value = more ? [...events.value, ...page.events] : page.events;
    cursor.value = page.next_cursor;
  } catch (e) {
    showError(e, (code) => t("error.load", { code }));
  } finally {
    loading.value = false;
  }
}
watch(
  () => session.workspaceId,
  () => load(),
  { immediate: true },
);

const days = computed(() => {
  const groups = new Map<string, ActivityEvent[]>();
  for (const event of events.value) {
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

const time = (iso: string) =>
  new Intl.DateTimeFormat(locale.value, { hour: "2-digit", minute: "2-digit" }).format(
    new Date(iso),
  );

const money = (value: Amount | undefined) =>
  value
    ? `${formatAmount(value.amount, exponentOf(value.currency), locale.value, value.currency)} ${value.currency}`
    : "—";

const categoryName = (id: string | null) =>
  store.categories.find((c) => c.id === id)?.name ?? t("operation.no_category");
const tagNames = (ids: unknown) =>
  Array.isArray(ids) && ids.length
    ? ids.map((id) => store.tags.find((tag) => tag.id === id)?.name ?? "?").join(", ")
    : "—";

function subject(event: ActivityEvent) {
  const data = (event.data ?? {}) as Snapshot;
  if (event.action.startsWith("transaction.")) {
    const lines = (data.lines as Line[] | undefined) ?? [];
    return (
      (data.description as string | null) ||
      (lines[0]?.category_id ? categoryName(lines[0].category_id) : null) ||
      t(`type.${data.type}` as never)
    );
  }
  if (event.action.startsWith("recurring.")) {
    return (
      (data.description as string | null) ||
      (data.category_id ? categoryName(data.category_id as string) : null) ||
      t(`type.${data.type}` as never)
    );
  }
  return (data.name ?? data.account_name ?? data.category_name ?? data.email ?? "") as string;
}

function title(event: ActivityEvent) {
  const key = `activity.${event.action}`;
  return has(key) ? t(key, { name: subject(event) }) : event.action;
}

function show(field: string, value: unknown, currency?: string): string {
  if (value === null || value === undefined || value === "") return "—";
  switch (field) {
    case "amounts":
      return money((value as Amount[])[0]);
    case "lines":
      return (value as Line[]).map((l) => categoryName(l.category_id)).join(", ") || "—";
    case "tag_ids":
      return tagNames(value);
    case "occurred_on":
      return formatDay(String(value), locale.value);
    case "type":
      return t(`type.${value}` as never);
    case "role":
      return t(`role.${value}` as never);
    case "limit":
    case "balance":
      return currency ? money({ amount: String(value), currency }) : String(value);
    case "archived":
      return value ? t("activity.yes") : t("activity.no");
    default:
      return typeof value === "object" ? JSON.stringify(value) : String(value);
  }
}

function label(field: string) {
  const key = `activity.field.${field}`;
  return has(key) ? t(key) : field;
}

function details(event: ActivityEvent): string[] {
  const changes = (event.changes ?? {}) as Record<string, [unknown, unknown]>;
  const data = (event.data ?? {}) as Snapshot;
  const currency = typeof data.currency === "string" ? data.currency : undefined;
  const lines = Object.entries(changes).map(
    ([field, [before, after]]) =>
      `${label(field)}: ${show(field, before, currency)} → ${show(field, after, currency)}`,
  );
  if (
    (event.action === "transaction.created" || event.action === "transaction.deleted") &&
    Array.isArray(data.amounts)
  ) {
    lines.push(money((data.amounts as Amount[])[0]));
  }
  if (event.action === "account.balance_adjusted" && data.difference) {
    lines.push(`${t("activity.field.difference")}: ${data.difference} ${data.currency}`);
  }
  return lines;
}
</script>

<template>
  <UiPageHeader>
    {{ t("nav.activity") }}
    <template #subtitle>{{ t("activity.subtitle") }}</template>
  </UiPageHeader>

  <p v-if="!loading && events.length === 0" class="muted">{{ t("activity.empty") }}</p>

  <section v-for="[day, list] in days" :key="day" class="day">
    <h2>{{ dayLabel(day) }}</h2>
    <div v-for="event in list" :key="event.id" class="event">
      <span class="time">{{ time(event.inserted_at) }}</span>
      <span class="actor">{{ event.actor.name }}</span>
      <div class="what">
        <span>{{ title(event) }}</span>
        <span v-for="(line, i) in details(event)" :key="i" class="detail">{{ line }}</span>
      </div>
    </div>
  </section>

  <UiButton v-if="cursor" variant="quiet" :disabled="loading" @click="load(true)">
    {{ t("activity.more") }}
  </UiButton>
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
  grid-template-columns: 56px 160px minmax(0, 1fr);
  gap: var(--space-3);
  padding: var(--space-2);
  border-bottom: 1px solid var(--rule);
}
.time,
.actor,
.detail,
.muted {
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
</style>
