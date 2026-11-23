import { isOpenOwn } from "@/accounts/own";
import { parseAmount } from "@/lib/money";
import type { Account, Category } from "@/lib/api/types";
import type { PostInput } from "@/workspace/transactions";
import * as debt from "./kinds/debt";
import * as expense from "./kinds/expense";
import * as transfer from "./kinds/transfer";
import type { Written } from "./text";

// What the field will record: built from what is written, what the server
// learnt from the history (hints) and what the person changed over it, in
// that order of strength from last to first. Each kind of operation is a
// module in kinds/ with its own fields; this file picks the kind and asks it.
// Nothing here knows Vue, the store or the network: all comes as arguments.

export type Kind = expense.Kind | "transfer" | "debt";
export const KINDS: Kind[] = ["expense", "income", "transfer", "debt"];
export type Draft = expense.ExpenseDraft | transfer.TransferDraft | debt.DebtDraft;

// Why an account was chosen: named in the line, or learnt from the
// operations with this description, in its category, or the member's habit.
export type Reason = "named" | "description" | "category" | "habit";
export type AccountChoice = { accountId: string; reason: Reason | null };

export type Hints = {
  description: string | null;
  kind: expense.Kind | null;
  categoryId: string | null;
  accounts: { accountId: string; reason: Exclude<Reason, "named"> }[];
};

export type Context = {
  accounts: Account[];
  categories: Category[];
  today: string;
  exponentOf: (currency: string) => number;
};

// Changes the person made by hand; each one wins over any guess.
export type Changes = {
  kind?: Kind;
  accountId?: string;
  categoryId?: string | null;
  date?: string;
  fromId?: string;
  toId?: string;
  personId?: string;
  direction?: "to" | "from";
};

export type Missing = "amount" | "account" | "from" | "to" | "person" | "same_currency";

// The kind: as picked, else a person with a word of giving or getting is a
// debt, an account named with a way is a transfer; the rest is an expense or
// an income, which that module tells apart.
function kindOf(written: Written, changes: Changes): Kind | null {
  if (changes.kind) return changes.kind;
  if (written.people.length && written.direction) return "debt";
  if (written.from.length || written.to.length) return "transfer";
  return null;
}

export function draftFrom(
  written: Written,
  hints: Hints | null,
  changes: Changes,
  ctx: Context,
): Draft {
  const kind = kindOf(written, changes);
  if (kind === "transfer") return transfer.build(written, hints, changes, ctx);
  if (kind === "debt") return debt.build(written, hints, changes, ctx);
  return expense.build(written, hints, { ...changes, kind: kind ?? undefined }, ctx);
}

export function missing(draft: Draft, ctx: Context): Missing[] {
  if (draft.kind === "transfer") return transfer.missing(draft, ctx);
  if (draft.kind === "debt") return debt.missing(draft);
  return expense.missing(draft);
}

// What must be opened before the draft can be recorded: a person's account
// in the currency of a debt.
export const toOpen = (draft: Draft, ctx: Context) =>
  draft.kind === "debt" ? debt.toOpen(draft, ctx) : null;

// The request that records the draft; null while something is missing or
// the amount is finer than the account's currency allows.
export function toInput(draft: Draft, ctx: Context): PostInput | null {
  if (draft.kind === "transfer") return transfer.toInput(draft, ctx);
  if (draft.kind === "debt") return debt.toInput(draft, ctx);
  return expense.toInput(draft, ctx);
}

// How the draft moves money, account by account: what comes into each (a
// minus: what leaves), as a decimal string. A debt moves the person's
// account too; it may not exist yet (`accountId` null, `personId` given).
export type Move = { accountId: string | null; personId?: string; amount: string };

export function moves(draft: Draft, ctx: Context): Move[] {
  if (!draft.amount) return [];
  const out = `-${draft.amount}`;
  if (draft.kind === "transfer")
    return draft.fromId && draft.toId
      ? [
          { accountId: draft.fromId, amount: out },
          { accountId: draft.toId, amount: draft.amount },
        ]
      : [];
  if (draft.kind === "debt") {
    if (!draft.accountId || !draft.personId) return [];
    const own = ctx.accounts.find((a) => a.id === draft.accountId);
    const theirs = ctx.accounts.find(
      (a) => a.person_id === draft.personId && a.currency === own?.currency && !a.archived_at,
    );
    const [mine, them] = draft.direction === "to" ? [out, draft.amount] : [draft.amount, out];
    return [
      { accountId: draft.accountId, amount: mine },
      { accountId: theirs?.id ?? null, personId: draft.personId, amount: them },
    ];
  }
  return draft.accountId
    ? [{ accountId: draft.accountId, amount: draft.kind === "expense" ? out : draft.amount }]
    : [];
}

// The own account the money moves in: spent from, got into, sent from,
// given from or got into. The arrows change it.
export const accountOf = (draft: Draft) =>
  draft.kind === "transfer" ? draft.fromId : draft.accountId;

// The amount in the account's currency, as recorded ("30000.00"); null
// while there is no account or the amount is finer than its currency.
export function amountIn(draft: Draft, ctx: Context): string | null {
  const account = ctx.accounts.find((a) => a.id === accountOf(draft));
  if (!account || !draft.amount) return null;
  const amount = parseAmount(draft.amount, ctx.exponentOf(account.currency));
  return amount.ok ? amount.value : null;
}

// Whether the account is a guess worth questioning: the palette offers the
// next one, the field opens the list of them.
export const unsure = (draft: Draft) =>
  (draft.kind === "expense" || draft.kind === "income") && !!draft.alternative;

// The choice `by` steps away from the one at `at` (-1: none yet), round
// the list of `count`.
export const stepChoice = (at: number, by: number, count: number) =>
  ((at < 0 ? (by > 0 ? -1 : 0) : at) + by + count) % count;

// Accounts to pick from: the likeliest first (with why), then the other open
// ones; all in one currency, that of the likeliest (an arrow must not turn
// 30 000 UZS into 30 000 USD); at most four, the chosen one always among
// them. The order does not follow the pick, so it stays put under the
// arrows.
export function accountChoices(draft: Draft, ctx: Context): AccountChoice[] {
  const picked = accountOf(draft);
  const ranked = draft.kind === "expense" || draft.kind === "income" ? draft.choices : [];
  const other = draft.kind === "transfer" ? draft.toId : null;
  const byId = (id: string | null | undefined) => ctx.accounts.find((a) => a.id === id);
  const currency = (byId(ranked[0]?.accountId) ?? byId(picked) ?? byId(other))?.currency;
  const rest = ctx.accounts
    .filter((a) => isOpenOwn(a) && (!currency || a.currency === currency))
    .map((a) => ({ accountId: a.id, reason: null }));
  const seen = new Set<string>();
  const list = [...ranked, ...rest].filter((c) => {
    if (c.accountId === other || seen.has(c.accountId)) return false;
    if (currency && byId(c.accountId)?.currency !== currency) return false;
    seen.add(c.accountId);
    return true;
  });
  const shown = list.slice(0, 4);
  const chosen = list.find((c) => c.accountId === picked);
  if (chosen && !shown.includes(chosen)) shown[shown.length - 1] = chosen;
  return shown;
}

// The change a pick makes.
export const pickAccount = (draft: Draft, accountId: string): Changes =>
  draft.kind === "transfer" ? { fromId: accountId } : { accountId };
