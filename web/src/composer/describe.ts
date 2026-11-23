import { leftAfter } from "@/accounts/own";
import type { DuePayment, Transaction } from "@/lib/api/types";
import { toRow } from "@/transactions/rows";
import type { Item } from "@/command/command";
import { formatDay, localDate, shiftDays } from "@/lib/dates";
import { dueTitle } from "@/recurring/targets";
import { exponentOf } from "@/lib/money";
import { store } from "@/workspace/store";
import { locale, t } from "@/lib/i18n";
import { negate, toDecimal, toMinor, typedAmount } from "@/lib/money";
import { money, moneyExact } from "@/lib/money/show";
import type { EntryForm } from "@/transactions/form";
import { debtAction } from "@/transactions/targets";
import { type Draft, type Reason, accountOf, moves } from "./draft";
import { categoryName } from "@/transactions/options";
import { context } from "./sources";

// How a draft is said where it is shown: the palette's row and the field's
// parts.

const REASONS: Partial<Record<Reason, "palette.as_usual" | "palette.often">> = {
  description: "palette.as_usual",
  category: "palette.as_usual",
  habit: "palette.often",
};

// Why the account was chosen: "как обычно", "чаще всего"; nothing when it
// was named or picked.
export const reasonText = (reason: Reason | null) => {
  const key = reason && REASONS[reason];
  return key ? t(key) : "";
};

// Whether the money leaves that account.
const leaves = (draft: Draft) =>
  draft.kind === "expense" ||
  draft.kind === "transfer" ||
  (draft.kind === "debt" && draft.direction === "to");

// "останется 1,9 млн UZS" or "не хватит 500 UZS" on an account that holds
// money, when money leaves it; nothing otherwise. A balance, so in the
// user's format.
export function leftText(draft: Draft, accountId: string | null = accountOf(draft)): string {
  const account = store.accounts.find((a) => a.id === accountId);
  if (!account || !leaves(draft) || !draft.amount) return "";
  const exponent = exponentOf(account.currency);
  const left = leftAfter(account, draft.amount, exponent);
  if (left === null) return "";
  const amount = money(toDecimal(left < 0n ? -left : left, exponent), account.currency);
  return t(left < 0n ? "palette.short" : "palette.left", { money: amount });
}

// A day as said near today: "сегодня", "вчера", else "16 ноября".
export function dayText(date: string) {
  if (date === localDate()) return t("date.today_short");
  if (date === shiftDays(localDate(), -1)) return t("date.yesterday_short");
  return formatDay(date, locale.value);
}

const accountName = (id: string | null) => store.accounts.find((a) => a.id === id)?.name ?? "";

// Where the money goes: "Карта · Cafe", "Карта → Наличные", "Дать в долг:
// Саша · Карта".
export function whereText(draft: Draft): string {
  if (draft.kind === "transfer") return `${accountName(draft.fromId)} → ${accountName(draft.toId)}`;
  if (draft.kind === "debt") {
    const person = store.people.find((p) => p.id === draft.personId)?.name ?? "";
    const way = debtText(draft.personId, draft.direction, draft.accountId);
    return `${way}: ${person} · ${accountName(draft.accountId)}`;
  }
  return [accountName(draft.accountId), categoryName(draft.categoryId)].filter(Boolean).join(" · ");
}

// The amount as it moves the account: leaving it with a minus.
export const signed = (draft: Draft) =>
  draft.amount && (leaves(draft) ? `-${draft.amount}` : draft.amount);

// "Дать в долг", "Вернуть долг": what giving or getting is with this person,
// by their balance in the account's currency.
export function debtText(
  personId: string | null,
  direction: "to" | "from",
  accountId: string | null,
) {
  const currency = store.accounts.find((a) => a.id === accountId)?.currency;
  return t(`entry.${debtAction(personId, direction, currency)}`);
}

// The full form, filled with the draft: for what the field does not do yet.
export function prefillOf(draft: Draft): Partial<EntryForm> {
  const base = {
    description: draft.description,
    ...(draft.amount ? { amount: draft.amount } : {}),
  };
  if (draft.kind === "transfer")
    return {
      ...base,
      ...(draft.fromId ? { accountId: draft.fromId } : {}),
      ...(draft.toId ? { toAccountId: draft.toId } : {}),
    };
  if (draft.kind === "debt")
    return {
      ...base,
      direction: draft.direction,
      ...(draft.accountId ? { accountId: draft.accountId } : {}),
      ...(draft.personId ? { personId: draft.personId } : {}),
    };
  return {
    ...base,
    ...(draft.categoryId ? { categoryId: draft.categoryId } : {}),
    ...(draft.accountId ? { accountId: draft.accountId } : {}),
  };
}

// What the draft does to each balance it touches: "Карта: 47 670 000 →
// 47 640 000 UZS". A balance is shown in its natural sign: what a card
// holds, what a credit card owes, what a person owes (minus: what I owe
// them); a person without an account in the currency starts from zero.
export function balanceLines(draft: Draft) {
  const ctx = context();
  const mine = store.accounts.find((a) => a.id === accountOf(draft));
  return moves(draft, ctx).flatMap((move) => {
    const account = store.accounts.find((a) => a.id === move.accountId);
    const currency = account?.currency ?? mine?.currency;
    if (!currency) return [];
    const exponent = exponentOf(currency);
    const name =
      account?.person_id || move.personId
        ? (store.people.find((p) => p.id === (account?.person_id ?? move.personId))?.name ?? "")
        : (account?.name ?? "");
    try {
      const before = toMinor(account?.balance ?? "0", exponent);
      const change = toMinor(move.amount, exponent);
      const after = account?.kind === "liability" ? before - change : before + change;
      const text = (minor: bigint) =>
        moneyExact(toDecimal(minor, exponent), currency, { code: false });
      return [{ name, before: text(before), after: text(after), currency }];
    } catch {
      return [];
    }
  });
}

// The field's own rows above what the engine finds: paying a payment due,
// writing a recent record again.
export function offerItems(
  due: DuePayment[],
  again: string[],
  act: { pay: (d: DuePayment) => void; write: (text: string) => void },
): Item[] {
  return [
    ...due.map((d) => ({
      group: t("home.due"),
      label: t("composer.pay", { title: dueTitle(d) }),
      hint: t("composer.waiting_since", { date: formatDay(d.due_on, locale.value) }),
      money: d.recurring.amount
        ? {
            amount: d.recurring.type === "income" ? d.recurring.amount : negate(d.recurring.amount),
            currency: d.recurring.currency,
          }
        : undefined,
      stay: true,
      run: () => act.pay(d),
    })),
    ...again.map((text) => ({
      group: t("home.again"),
      label: text,
      stay: true,
      run: () => act.write(text),
    })),
  ];
}

// Operations as one would type them again ("Кофе 30000"): one per
// description, expenses and incomes only, newest first.
export function againTexts(transactions: Transaction[], limit = 4): string[] {
  const seen = new Set<string>();
  return transactions
    .flatMap((tx) => {
      const row = toRow(tx);
      if (!row.description || !["expense", "income"].includes(row.type)) return [];
      const key = row.description.toLocaleLowerCase();
      if (seen.has(key)) return [];
      seen.add(key);
      const amount = row.money.amount.startsWith("-") ? negate(row.money.amount) : row.money.amount;
      return [`${row.description} ${typedAmount(amount)}`];
    })
    .slice(0, limit);
}
