import type { Transaction } from "@/lib/api/types";
import { createRecurring } from "@/workspace/recurring";
import { ask } from "@/ui/confirm";
import { t } from "@/lib/i18n";
import { failedToSave, showInfo } from "@/app/notice";
import { SYSTEM_ACCOUNT_TYPES } from "@/transactions/rows";

// "Repeat every month" turns a paid operation into a recurring one; the
// operation itself counts as the payment of its date.
export const repeatable = (tx: Transaction) => ["expense", "income", "transfer"].includes(tx.type);

export async function repeat(tx: Transaction) {
  const own = tx.entries.filter((e) => !SYSTEM_ACCOUNT_TYPES.has(e.account_type));
  const out = own.find((e) => e.amount.startsWith("-"));
  const into = own.find((e) => !e.amount.startsWith("-"));
  const source = tx.type === "income" ? into : out;
  if (!source) return;
  const day = Number(tx.occurred_on.slice(8));
  const sure = await ask({
    title: t("recurring.repeat_title"),
    text: t("recurring.repeat_text", { day }),
    confirm: t("recurring.repeat_confirm"),
  });
  if (!sure) return;
  try {
    await createRecurring({
      type: tx.type as "expense" | "income" | "transfer",
      account_id: source.account_id,
      to_account_id: tx.type === "transfer" ? (into?.account_id ?? null) : null,
      category_id: tx.entries.find((e) => e.category_id)?.category_id ?? null,
      amount: source.amount.replace(/^-/, ""),
      description: tx.description ?? null,
      unit: "month",
      every: 1,
      anchor_on: tx.occurred_on,
      transaction_id: tx.id,
    });
    showInfo(t("recurring.repeat_done", { day }));
  } catch (error) {
    failedToSave(error);
  }
}
