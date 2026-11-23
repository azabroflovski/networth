import { isOpenOwn } from "@/accounts/own";
import type { Suggestion } from "@/lib/api/types";
import { exponentOf } from "@/lib/money";
import { store } from "@/workspace/store";
import { suggestEntry } from "@/workspace/transactions";
import { localDate } from "@/lib/dates";
import { session } from "@/app/session";
import type { Context, Hints } from "./draft";
import type { Known } from "./text";

// What the draft is built from, taken from the app: its data now, and what
// the server learnt from the history.

export const context = (): Context => ({
  accounts: store.accounts,
  categories: store.categories,
  today: localDate(),
  exponentOf,
});

// Names a line can mention: open own accounts, people, known currencies.
export const known = (): Known => ({
  accounts: store.accounts.filter(isOpenOwn),
  people: store.people,
  currencies: store.currencies.map((c) => c.code),
});

// What the server learnt from the history about a description, asked once
// for the field and the palette alike. Anything written changes the history
// (and the net worth the store reloads with it), so the answers are kept
// only until then.
const asked = new Map<string, Promise<Hints>>();
let history: { workspace: string | null; netWorth: unknown } | null = null;

export function hintsFor(
  description: string,
  guess: { kind?: Hints["kind"]; categoryId?: string | null } = {},
): Promise<Hints> {
  if (history?.workspace !== session.workspaceId || history.netWorth !== store.netWorth) {
    asked.clear();
    history = { workspace: session.workspaceId, netWorth: store.netWorth };
  }
  const key = `${description.toLocaleLowerCase()}:${guess.kind ?? ""}:${guess.categoryId ?? ""}`;
  let hints = asked.get(key);
  if (!hints) {
    hints = suggestEntry({
      description,
      type: guess.kind ?? undefined,
      category_id: guess.categoryId ?? undefined,
    }).then(toHints);
    hints.catch(() => asked.delete(key));
    asked.set(key, hints);
  }
  return hints;
}

const toHints = (s: Suggestion): Hints => ({
  description: s.description ?? null,
  kind: s.type ?? null,
  categoryId: s.category_id ?? null,
  accounts: s.accounts.map((a) => ({ accountId: a.account_id, reason: a.reason })),
});
