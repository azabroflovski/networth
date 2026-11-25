import {
  PhBank,
  PhCardholder,
  PhCreditCard,
  PhMoney,
  PhPiggyBank,
  PhReceipt,
  PhVault,
} from "@phosphor-icons/vue";
import type { Component } from "vue";
import type { Account } from "@/lib/api/types";

// The kinds of one's own accounts, picked by sight: money I have first, then
// money I owe, marked as debt.
export type Kind = Exclude<Account["type"], "person">;
export type Side = "money" | "debt";

export const KIND_GROUPS: { key: Side; types: { type: Kind; icon: Component }[] }[] = [
  {
    key: "money",
    types: [
      { type: "card", icon: PhCreditCard },
      { type: "cash", icon: PhMoney },
      { type: "bank", icon: PhBank },
      { type: "deposit", icon: PhVault },
      { type: "savings", icon: PhPiggyBank },
    ],
  },
  {
    key: "debt",
    types: [
      { type: "credit_card", icon: PhCardholder },
      { type: "loan", icon: PhReceipt },
    ],
  },
];

// An own account as its form gives it: the opening balance in the natural
// sign (what is owed, for a card or a loan).
export type AccountValues = {
  type: Kind;
  name: string;
  currency: string;
  opening_balance: string;
};

export const isOwed = (kind: Kind) => kind === "credit_card" || kind === "loan";

const ICONS = new Map<string, Component>(
  KIND_GROUPS.flatMap((g) => g.types.map((k) => [k.type, k.icon] as const)),
);
export const kindIcon = (type: string) => ICONS.get(type);
