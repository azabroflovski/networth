import type { Account } from "@/api/types";

type Named = Pick<Account, "id" | "name" | "currency">;

// An account's name where accounts are picked: with its currency when another
// open account among `accounts` has the same name ("Карта · USD").
export function accountLabelAmong(
  account: Named,
  accounts: Pick<Account, "id" | "name" | "type" | "archived_at">[],
): string {
  const name = account.name.toLowerCase();
  const twin = accounts.some(
    (a) =>
      a.id !== account.id && !a.archived_at && a.type !== "person" && a.name.toLowerCase() === name,
  );
  return twin ? `${account.name} · ${account.currency}` : account.name;
}
