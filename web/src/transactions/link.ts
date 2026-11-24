import type { Transaction } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import { showInfo } from "@/app/notice";

// A link to the operation for anyone in the workspace (?op=, the operations
// page opens on its day).
export async function copyLink(tx: Transaction) {
  const url = `${location.origin}/transactions?op=${tx.id}`;
  try {
    await navigator.clipboard.writeText(url);
    showInfo(t("transaction.link_copied"));
  } catch {
    showInfo(url);
  }
}
