import { t } from "@/lib/i18n";
import { categoryName } from "./options";
import type { Row } from "./rows";

// The first column is what the user wrote, else (quieter) what the operation
// is; the second is always the category or who or where the money went.
export const categoryNames = (row: Row) =>
  row.categoryIds.map(categoryName).filter(Boolean).join(", ");

const kindTitle: Record<Row["kind"], Parameters<typeof t>[0]> = {
  expense: "type.expense",
  income: "type.income",
  transfer: "type.transfer",
  exchange: "type.exchange",
  gave: "debt.gave",
  got: "debt.got",
  written_off: "person.step.written_off",
  forgiven_me: "person.step.forgiven_me",
  opening_balance: "type.opening_balance",
  opening_debt: "list.opening_debt",
  adjustment: "type.adjustment",
};

export const kindLabel = (row: Row) =>
  row.debtAction ? t(`person.step.${row.debtAction}`) : t(kindTitle[row.kind]);

export const title = (row: Row) => row.description ?? kindLabel(row);

export function otherText(row: Row): string {
  const other = row.other;
  switch (other.kind) {
    case "categories":
      if (row.lines.length) return t("list.split");
      return categoryNames(row) || t("transaction.no_category");
    // Between my own accounts the row's account comes first ("Карта → Вклад");
    // on an account's page, where the money went or came from.
    case "account":
      return other.arrow === "move"
        ? `→ ${other.name}`
        : t(other.arrow === "out" ? "list.to_account" : "list.from_account", { name: other.name });
    case "person":
      return other.owesMe === undefined
        ? other.name
        : `${other.name} · ${t(other.owesMe ? "person.after.owes_me" : "person.after.i_owe")}`;
    case "before_tracking":
      return t("list.before_tracking");
    case "difference":
      return t("list.reconcile_difference");
  }
}
