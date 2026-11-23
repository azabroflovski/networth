import { isOpenOwn, leftAfter } from "@/accounts/own";
import type { Account } from "@/lib/api/types";
import type { PostInput } from "@/workspace/transactions";
import { parseAmount } from "@/lib/money";
import { normalize } from "@/lib/search";
import type { AccountChoice, Changes, Context, Hints, Missing } from "../draft";
import { incomeWord, type Written } from "../text";

// An expense or an income: money leaves or comes into one account, in a
// category.

export type Kind = "expense" | "income";

export type ExpenseDraft = {
  kind: Kind;
  // As written last time with this description ("Кофе", not "кофе").
  description: string;
  amount: string | null;
  date: string;
  accountId: string | null;
  categoryId: string | null;
  // The accounts it could go on, likeliest first; the chosen one's reason,
  // and the next one, offered when the choice is not sure.
  choices: AccountChoice[];
  reason: AccountChoice["reason"];
  alternative: AccountChoice | null;
  // Whether anything told what it is (the history or the words), beyond an
  // amount: a word alone is an entry only then.
  known: boolean;
};

// What the words alone tell, before any history: a category of that name
// ("зп" reads as "зарплата"), or a word that says money came in.
export function fromWords(description: string, ctx: Context) {
  const income = incomeWord(description);
  const name = normalize(income ?? description);
  const category = ctx.categories
    .filter((c) => !c.archived_at && (!income || c.kind === "income"))
    .find((c) => normalize(c.name) === name);
  if (category) return { kind: category.kind, categoryId: category.id };
  return income ? { kind: "income" as const, categoryId: null } : null;
}

// Accounts it could go on, likeliest first: those the server suggests,
// among those the line names, if any, and in the currency written. One
// account named is the choice; several ("usd" for two USD accounts) go in
// the suggested order. Without either, every open account in the currency
// written, or the only open one. One with too little for an expense goes
// last.
function rank(written: Written, kind: Kind, hints: Hints | null, ctx: Context): AccountChoice[] {
  const named = written.named.length ? written.named : null;
  const fits = (a: Account) =>
    isOpenOwn(a) &&
    (!written.currency || a.currency === written.currency) &&
    (!named || named.includes(a.id));
  const byId = (id: string) => ctx.accounts.find((a) => a.id === id);
  const suggested: AccountChoice[] = (hints?.accounts ?? []).filter((c) => {
    const account = byId(c.accountId);
    return account && fits(account);
  });

  let list: AccountChoice[];
  if (named?.length === 1) {
    list = named
      .filter((id) => byId(id) && fits(byId(id)!))
      .map((accountId) => ({
        accountId,
        reason: "named" as const,
      }));
  } else if (named) {
    list = [
      ...suggested,
      ...named
        .filter((id) => byId(id) && fits(byId(id)!) && !suggested.some((c) => c.accountId === id))
        .map((accountId) => ({ accountId, reason: null })),
    ];
  } else {
    list = suggested;
  }
  if (!list.length) {
    const open = ctx.accounts.filter(fits);
    if (written.currency || open.length === 1)
      list = open.map((a) => ({ accountId: a.id, reason: null }));
  }

  const short = (c: AccountChoice) => {
    if (kind !== "expense" || !written.amount) return false;
    const account = byId(c.accountId)!;
    const left = leftAfter(account, written.amount, ctx.exponentOf(account.currency));
    return left !== null && left < 0n;
  };
  return [...list.filter((c) => !short(c)), ...list.filter(short)];
}

// The next account in the same currency is offered unless the first is
// sure: named in the line, or the one used for this description when no
// other was.
function alternativeTo(choices: AccountChoice[], ctx: Context): AccountChoice | null {
  const [first] = choices;
  const currency = (id: string) => ctx.accounts.find((a) => a.id === id)?.currency;
  const second = choices.find(
    (c) => c !== first && first && currency(c.accountId) === currency(first.accountId),
  );
  if (!first || !second) return null;
  if (first.reason === "named") return null;
  if (first.reason === "description" && second.reason !== "description") return null;
  return second;
}

export function build(
  written: Written,
  hints: Hints | null,
  changes: Changes & { kind?: Kind },
  ctx: Context,
): ExpenseDraft {
  const words = hints?.kind ? null : fromWords(written.description, ctx);
  const kind = changes.kind ?? hints?.kind ?? words?.kind ?? "expense";
  const guessedCategory = hints?.kind
    ? hints.kind === kind
      ? hints.categoryId
      : null
    : words?.kind === kind
      ? words.categoryId
      : null;
  const choices = rank(written, kind, hints, ctx);
  const chosen = changes.accountId !== undefined;
  return {
    kind,
    description: hints?.description ?? written.description,
    amount: written.amount ?? null,
    date: changes.date ?? ctx.today,
    accountId: chosen ? changes.accountId! : (choices[0]?.accountId ?? null),
    categoryId: changes.categoryId !== undefined ? changes.categoryId : guessedCategory,
    choices,
    reason: chosen ? null : (choices[0]?.reason ?? null),
    alternative: chosen ? null : alternativeTo(choices, ctx),
    known: !!(hints?.kind || words),
  };
}

export function missing(draft: ExpenseDraft): Missing[] {
  return [
    ...(draft.amount ? [] : (["amount"] as const)),
    ...(draft.accountId ? [] : (["account"] as const)),
  ];
}

export function toInput(draft: ExpenseDraft, ctx: Context): PostInput | null {
  const account = ctx.accounts.find((a) => a.id === draft.accountId);
  if (!account || !draft.amount) return null;
  const amount = parseAmount(draft.amount, ctx.exponentOf(account.currency));
  if (!amount.ok) return null;
  return {
    type: draft.kind,
    account_id: account.id,
    lines: [{ amount: amount.value, category_id: draft.categoryId }],
    description: draft.description.trim() || null,
    occurred_on: draft.date,
  };
}
