import type { DuePayment, Recurring } from "@/lib/api/types";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import { accountLabel, categoryName, categoryOptions } from "@/transactions/options";
import type { Option } from "@/ui/UiCombobox.vue";
import { parseSchedule, SCHEDULES, type Unit } from "./schedule";
import { isOpenOwn } from "@/accounts/own";

// Choices of a recurring payment, shared by its form and the list.

export const scheduleLabel = (unit: Unit, every: number) =>
  every === 1 ? t(`recurring.every.${unit}`) : t(`recurring.every_n.${unit}`, { n: every });

export function scheduleOptions(current?: string): Option[] {
  const values =
    current && !SCHEDULES.includes(current as never) ? [...SCHEDULES, current] : SCHEDULES;
  return values.map((value) => {
    const { unit, every } = parseSchedule(value);
    return { value, label: scheduleLabel(unit, every) };
  });
}

const currencyOf = (id: string | null) => store.accounts.find((a) => a.id === id)?.currency;

// Each kind starts with "no category": a template keeps its kind without one.
const categoryGroup = (kind: "expense" | "income") =>
  [{ value: "", label: t("transaction.no_category") }, ...categoryOptions(kind)].map((o) => ({
    ...o,
    value: `${kind}:${o.value}`,
    group: t(`recurring.group.${kind}`),
  }));

// "Category or to": an expense or income category, or an account to move money to.
// Values: "expense:<id>", "income:<id>", "acc:<id>"; "expense:" and "income:" are without category.
export function targetOptions(accountId: string | null): Option[] {
  const currency = currencyOf(accountId);
  return [
    ...categoryGroup("expense"),
    ...categoryGroup("income"),
    ...store.accounts
      .filter((a) => isOpenOwn(a) && a.id !== accountId && (!currency || a.currency === currency))
      .map((a) => ({
        value: `acc:${a.id}`,
        label: accountLabel(a),
        group: t("recurring.group.transfer"),
      })),
  ];
}

export function targetValue(item: Pick<Recurring, "type" | "category_id" | "to_account_id">) {
  if (item.type === "transfer") return `acc:${item.to_account_id}`;
  return `${item.type}:${item.category_id ?? ""}`;
}

export function targetChanges(value: string | null) {
  if (value?.startsWith("acc:"))
    return { type: "transfer" as const, to_account_id: value.slice(4), category_id: null };
  const [kind, id] = (value ?? "expense:").split(":");
  return { type: kind as "expense" | "income", category_id: id || null, to_account_id: null };
}

// A recurring payment by name: its description, else its category, else
// its kind.
export const recurringTitle = (r: Recurring) =>
  r.description ?? (categoryName(r.category_id ?? null) || t(`type.${r.type}`));

// A payment waiting to be confirmed, as the list of them names it.
export const dueTitle = (d: DuePayment) => recurringTitle(d.recurring);
