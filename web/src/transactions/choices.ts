import { t } from "@/lib/i18n";
import type { Option } from "@/ui/UiCombobox.vue";
import { store } from "@/workspace/store";
import { accountOptions, categoryOptions } from "./options";
import { currencyOf } from "./targets";

// What the entry form's lists offer, by what is typed in them.

// The category field also takes an account or a person: typing a name there
// switches the kind, so a transfer needs no trip to the tabs (values `acc:`
// and `person:`). A new category comes last (`new:`): "Саша" means the
// person, not a category to create.
export function categoryChoices(
  kind: "expense" | "income",
  search: string,
  accountId: string | null,
): Option[] {
  const options: Option[] = categoryOptions(kind);
  const name = search.trim();
  if (!name) return options;
  const same = (label: string) => label.toLowerCase() === name.toLowerCase();
  for (const a of accountOptions.value)
    if (a.value !== accountId)
      options.push({ value: `acc:${a.value}`, label: a.label, group: t("target.group.transfer") });
  for (const p of store.people)
    options.push({ value: `person:${p.id}`, label: p.name, group: t("target.group.debt") });
  if (!options.some((o) => same(o.label)))
    options.push({
      value: `new:${name}`,
      label: t(`target.new_${kind}`, { name }),
      group: t("target.create"),
    });
  return options;
}

// The people, and a new one by the name typed (`new:`).
export function personChoices(search: string): Option[] {
  const options: Option[] = store.people.map((p) => ({ value: p.id, label: p.name }));
  const name = search.trim();
  if (name && !options.some((o) => o.label.toLowerCase() === name.toLowerCase()))
    options.push({ value: `new:${name}`, label: t("entry.new_person", { name }) });
  return options;
}

// Where a transfer goes: my other accounts, those in another currency marked
// as an exchange.
export function toAccountChoices(accountId: string | null, currency: string | undefined) {
  return accountOptions.value
    .filter((a) => a.value !== accountId)
    .map((a) => {
      const other = currencyOf(a.value);
      return other && other !== currency ? { ...a, hint: `${t("target.exchange")} · ${other}` } : a;
    });
}
