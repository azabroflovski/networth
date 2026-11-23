import { isOpenOwn } from "@/accounts/own";
import type { PostInput } from "@/workspace/transactions";
import { parseAmount } from "@/lib/money";
import type { Changes, Context, Hints, Missing } from "../draft";
import type { Written } from "../text";
import { pick } from "./transfer";

// Money given to a person or got from one ("дал Саше 100000"): a transfer
// between an own account and the person's account in its currency, which
// is opened on recording if there is none yet. Whether it is a loan or a
// repayment the balance tells, not the person.

export type DebtDraft = {
  kind: "debt";
  description: string;
  amount: string | null;
  date: string;
  accountId: string | null;
  personId: string | null;
  direction: "to" | "from";
};

// The account: named in the line, else the usual one (by the hints), else
// the only open one in the currency written.
function accountFor(written: Written, hints: Hints | null, ctx: Context): string | null {
  const named = pick(written.named, written, ctx);
  if (named) return named;
  const usual = pick(
    (hints?.accounts ?? []).map((c) => c.accountId),
    written,
    ctx,
  );
  if (usual) return usual;
  const open = ctx.accounts.filter(
    (a) => isOpenOwn(a) && (!written.currency || a.currency === written.currency),
  );
  return open.length === 1 ? open[0]!.id : null;
}

export function build(
  written: Written,
  hints: Hints | null,
  changes: Changes,
  ctx: Context,
): DebtDraft {
  return {
    kind: "debt",
    description: written.description,
    amount: written.amount ?? null,
    date: changes.date ?? ctx.today,
    accountId: changes.accountId ?? accountFor(written, hints, ctx),
    personId: changes.personId ?? written.people[0] ?? null,
    direction: changes.direction ?? written.direction ?? "to",
  };
}

export function missing(draft: DebtDraft): Missing[] {
  return [
    ...(draft.amount ? [] : (["amount"] as const)),
    ...(draft.personId ? [] : (["person"] as const)),
    ...(draft.accountId ? [] : (["account"] as const)),
  ];
}

// The person's account in the currency of the own one, if there is one.
function personAccount(draft: DebtDraft, ctx: Context) {
  const own = ctx.accounts.find((a) => a.id === draft.accountId);
  const theirs = ctx.accounts.find(
    (a) => a.person_id === draft.personId && a.currency === own?.currency && !a.archived_at,
  );
  return { own, theirs };
}

// What has to be opened before recording: the person's account in the
// currency, when there is none.
export function toOpen(draft: DebtDraft, ctx: Context) {
  const { own, theirs } = personAccount(draft, ctx);
  return own && draft.personId && !theirs
    ? { personId: draft.personId, currency: own.currency }
    : null;
}

export function toInput(draft: DebtDraft, ctx: Context): PostInput | null {
  const { own, theirs } = personAccount(draft, ctx);
  if (missing(draft).length || !own || !theirs) return null;
  const amount = parseAmount(draft.amount!, ctx.exponentOf(own.currency));
  if (!amount.ok) return null;
  const [from, to] = draft.direction === "to" ? [own, theirs] : [theirs, own];
  return {
    type: "transfer",
    from_account_id: from.id,
    to_account_id: to.id,
    amount: amount.value,
    description: draft.description.trim() || null,
    occurred_on: draft.date,
  };
}
