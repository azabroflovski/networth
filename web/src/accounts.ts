import type { Account } from "@/api/types";

type Kinded = Pick<Account, "type" | "archived_at">;

// One's own account: not the settlement with a person, which is a debt shown
// through the person.
export const isOwn = (account: Pick<Account, "type">) => account.type !== "person";

// One's own account still in use: where money is recorded and picked.
export const isOpenOwn = (account: Kinded) => isOwn(account) && !account.archived_at;
