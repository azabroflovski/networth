import { isOpenOwn } from "@/accounts/own";
import type { Account } from "@/lib/api/types";
import type { PostInput } from "@/workspace/transactions";
import { parseAmount } from "@/lib/money";
import type { Changes, Context, Hints, Missing } from "../draft";
import type { Written } from "../text";

// Money moved between two own accounts of one currency ("с карты на нал
// 5000"). Between currencies it is an exchange, which the full form takes.

export type TransferDraft = {
  kind: "transfer";
  description: string;
  amount: string | null;
  date: string;
  fromId: string | null;
  toId: string | null;
};

// The first open own account of those named, in the currency written.
export function pick(ids: string[], written: Written, ctx: Context): string | null {
  const fits = (a: Account) =>
    isOpenOwn(a) && (!written.currency || a.currency === written.currency);
  return ids.find((id) => ctx.accounts.some((a) => a.id === id && fits(a))) ?? null;
}

// Without "from", the account it usually goes from (by the hints), else
// the only other open account in the currency of "to".
function fromFor(toId: string | null, hints: Hints | null, ctx: Context): string | null {
  const to = ctx.accounts.find((a) => a.id === toId);
  if (!to) return null;
  const others = ctx.accounts.filter(
    (a) => isOpenOwn(a) && a.id !== to.id && a.currency === to.currency,
  );
  const usual = hints?.accounts.find((c) => others.some((a) => a.id === c.accountId));
  return usual?.accountId ?? (others.length === 1 ? others[0]!.id : null);
}

export function build(
  written: Written,
  hints: Hints | null,
  changes: Changes,
  ctx: Context,
): TransferDraft {
  const toId = changes.toId ?? pick(written.to, written, ctx);
  const fromId =
    changes.fromId ??
    pick(written.from, written, ctx) ??
    pick(written.named, written, ctx) ??
    fromFor(toId, hints, ctx);
  return {
    kind: "transfer",
    description: written.description,
    amount: written.amount ?? null,
    date: changes.date ?? ctx.today,
    fromId,
    toId: toId === fromId ? null : toId,
  };
}

const currencyOf = (id: string | null, ctx: Context) =>
  ctx.accounts.find((a) => a.id === id)?.currency;

export function missing(draft: TransferDraft, ctx: Context): Missing[] {
  const from = currencyOf(draft.fromId, ctx);
  const to = currencyOf(draft.toId, ctx);
  return [
    ...(draft.amount ? [] : (["amount"] as const)),
    ...(draft.fromId ? [] : (["from"] as const)),
    ...(draft.toId ? [] : (["to"] as const)),
    ...(from && to && from !== to ? (["same_currency"] as const) : []),
  ];
}

export function toInput(draft: TransferDraft, ctx: Context): PostInput | null {
  if (missing(draft, ctx).length) return null;
  const amount = parseAmount(draft.amount!, ctx.exponentOf(currencyOf(draft.fromId, ctx)!));
  if (!amount.ok) return null;
  return {
    type: "transfer",
    from_account_id: draft.fromId!,
    to_account_id: draft.toId!,
    amount: amount.value,
    description: draft.description.trim() || null,
    occurred_on: draft.date,
  };
}
