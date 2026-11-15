import { computed } from "vue";
import type { Account, Category } from "@/api/types";
import { locale } from "@/i18n";
import { formatAmount } from "@/money";
import { exponentOf, store } from "@/data";
import { recentAccounts } from "@/recentAccounts";
import { accountLabelAmong } from "./accountLabel";
import type { Option } from "@/ui/UiCombobox.vue";
import { isOpenOwn } from "@/accounts";

export function categoryName(id: string | null): string | null {
  return store.categories.find((c) => c.id === id)?.name ?? null;
}

export function categoryOptions(kind: Category["kind"]): Option[] {
  const active = store.categories.filter((c) => c.kind === kind && !c.archived_at);
  return active
    .filter((c) => c.parent_id === null)
    .flatMap((parent) => [
      { value: parent.id, label: parent.name },
      ...active
        .filter((c) => c.parent_id === parent.id)
        .map((c) => ({ value: c.id, label: `${parent.name} · ${c.name}` })),
    ]);
}

// Recently used accounts first, the rest in their usual order.
function recentRank(id: string) {
  const i = recentAccounts.value.indexOf(id);
  return i === -1 ? recentAccounts.value.length : i;
}

// An account's name where accounts are picked, with its currency when needed.
export const accountLabel = (account: Pick<Account, "id" | "name" | "currency">) =>
  accountLabelAmong(account, store.accounts);

export const accountOptions = computed<Option[]>(() => {
  // A person's account is chosen through the person ("gave", "got"), not here.
  return store.accounts
    .filter(isOpenOwn)
    .toSorted((a, b) => recentRank(a.id) - recentRank(b.id))
    .map((a) => ({
      value: a.id,
      label: accountLabel(a),
      hint: `${formatAmount(a.balance, exponentOf(a.currency), locale.value, a.currency)} ${a.currency}`,
    }));
});
