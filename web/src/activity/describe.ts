import type { ActivityEvent } from "@/api/types";
import { exponentOf, store } from "@/data";
import { formatDay } from "@/dates";
import { has, locale, t } from "@/i18n";
import { formatAmount } from "@/money";

// An event of the activity log in words: what happened to what, and what
// changed, as the journal and an operation's history say it.

type Snapshot = Record<string, unknown>;
type Amount = { amount: string; currency: string; account_name?: string };
type Line = { amount: string; currency: string; category_id: string | null };

export const eventTime = (iso: string) =>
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

export function eventTitle(event: ActivityEvent) {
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

export function eventDetails(event: ActivityEvent): string[] {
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
