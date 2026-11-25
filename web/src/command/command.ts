import { computed, nextTick, type Ref, ref, watch } from "vue";
import { type RouteLocationRaw, useRouter } from "vue-router";
import { isOpenOwn } from "@/accounts/own";
import type { Transaction, TransactionTotals } from "@/lib/api/types";
import { leftText, prefillOf, reasonText, signed, whereText } from "@/composer/describe";
import { type Hints, type Kind, type Reason, accountOf, draftFrom } from "@/composer/draft";
import { fromWords } from "@/composer/kinds/expense";
import { context, hintsFor, known } from "@/composer/sources";
import { read } from "@/composer/text";
import { findTransactions, transactionTotals } from "@/workspace/transactions";
import { store } from "@/workspace/store";
import { formatDay, localDate, monthRange } from "@/lib/dates";
import { locale, count, t } from "@/lib/i18n";
import { isZero, negate } from "@/lib/money";
import { money } from "@/lib/money/show";
import { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import { accountLabel, categoryName } from "@/transactions/options";
import { toRow } from "@/transactions/rows";
import { openEntry } from "@/transactions/prefill";
import { KINDS } from "@/transactions/form";
import { PAGES } from "@/app/pages";
import { dueNow } from "@/recurring/due";
import { dueTitle, recurringTitle } from "@/recurring/targets";
import { selectWorkspace, session } from "@/app/session";
import { SECTIONS } from "@/settings/sections";
import { matches, startsWith } from "@/lib/search";
import { loadUses, noteUse, useScore, uses } from "./palette";

export type Item = {
  // What the item opens, for the memory of uses; none for one-off answers.
  key?: string;
  group: string;
  label: string;
  hint?: string;
  keys?: string;
  money?: { amount: string; currency: string };
  // A search: shown with a magnifier, run in place (the field stays open).
  icon?: boolean;
  stay?: boolean;
  run: () => void;
};

const accountName = (id: string | null) => store.accounts.find((a) => a.id === id)?.name ?? "";
const parentOf = (id?: string | null) => store.categories.find((c) => c.id === id)?.name;
const text = (i: Item) => `${i.label} ${i.hint ?? ""} ${i.group}`;

// What was spent, or what came in when nothing was.
function sums(totals: TransactionTotals) {
  const spent = totals.currencies.filter((c) => !isZero(c.spent));
  return spent.length
    ? spent.map((c) => money(c.spent, c.currency))
    : totals.currencies
        .filter((c) => !isZero(c.received))
        .map((c) => money(c.received, c.currency));
}

// What the found operations come to, said once above them: how many, what
// was spent (or came in, if nothing was spent), and this month's part.
function foundSentence({ all, month }: Found) {
  const spentAll = all.currencies.some((c) => !isZero(c.spent));
  const total = sums(all).join(", ");
  const now = month.count && month.count < all.count ? sums(month).join(", ") : "";
  return [
    t("found.count", { ops: count("count.ops", all.count) }),
    total && `${spentAll ? t("found.spent") : t("found.received")} ${total}`,
    now && `${t("palette.this_month")} ${now}`,
  ]
    .filter(Boolean)
    .join(" · ");
}

type Found = {
  q: string;
  transactions: Transaction[];
  all: TransactionTotals;
  month: TransactionTotals;
  hints: Hints;
};

// The ⌘K engine: what is typed, what it offers and running it. Record an
// operation, go anywhere in the app by its name, find operations and what
// they come to. The palette shows it in a window, the home page in place;
// `done` is called when an item leaves the field (the window closes). The
// home page's field gives its own `query`, `offers` (what comes first for
// the text; for the empty field, instead of the window's start list) and
// `record` (an entry starts there instead of opening the form).
export function useCommand(
  done: () => void,
  options: {
    query?: Ref<string>;
    offers?: (q: string) => Item[];
    record?: (kind: Kind) => void;
  } = {},
) {
  const { offers, record } = options;
  const router = useRouter();
  loadUses();

  const go = (to: RouteLocationRaw) => () => router.push(to);

  const writeItems = computed<Item[]>(() => [
    ...KINDS.map((kind) => ({
      key: `write:${kind}`,
      group: t("palette.write"),
      label: t(`type.${kind}`),
      run: () => openEntry(kind),
    })),
    {
      key: "write:account",
      group: t("palette.write"),
      label: t("account.new_title"),
      run: () => (newAccountDialog.open = true),
    },
  ]);

  const items = computed<Item[]>(() => {
    const accounts = t("sidebar.accounts");
    const debts = t("sidebar.debts");
    const categories = t("settings.section.categories");
    const settings = t("nav.settings");
    const workspaces = t("workspace.list");
    return [
      ...PAGES.map((p) => ({
        key: `page:${p.name}`,
        group: t("palette.pages"),
        label: t(p.label),
        keys: `G ${p.key}`,
        run: go({ name: p.name }),
      })),
      ...writeItems.value,
      ...store.accounts.filter(isOpenOwn).map((a) => ({
        key: `account:${a.id}`,
        group: accounts,
        label: accountLabel(a),
        run: go(`/accounts/${a.id}`),
      })),
      // As in the sidebar: people with a debt account still open.
      ...store.people
        .filter((p) => store.accounts.some((a) => a.person_id === p.id && !a.archived_at))
        .map((p) => ({
          key: `person:${p.id}`,
          group: debts,
          label: p.name,
          run: go(`/people/${p.id}`),
        })),
      ...store.categories
        .filter((c) => !c.archived_at)
        .map((c) => ({
          key: `category:${c.id}`,
          group: categories,
          label: c.name,
          hint:
            parentOf(c.parent_id) ?? t(`target.${c.kind === "expense" ? "expenses" : "income"}`),
          run: go(`/categories/${c.id}`),
        })),
      // Recurring payments: what and how much, and when next ("когда там
      // интернет"); their page has the rest.
      ...store.recurring.map((r) => ({
        key: `recurring:${r.id}`,
        group: t("nav.recurring"),
        label: recurringTitle(r),
        hint: r.paused_at
          ? t("recurring.paused")
          : t("palette.next_on", { date: formatDay(r.next_due_on, locale.value) }),
        money: r.amount
          ? { amount: r.type === "income" ? r.amount : negate(r.amount), currency: r.currency }
          : undefined,
        run: go({ name: "recurring" }),
      })),
      ...SECTIONS.map((section) => ({
        key: `settings:${section}`,
        group: settings,
        label: t(`settings.section.${section}`),
        run: go({ query: { settings: section } }),
      })),
      ...session.workspaces
        .filter((w) => w.id !== session.workspaceId)
        .map((w) => ({
          group: workspaces,
          label: w.name,
          run: () => {
            selectWorkspace(w.id);
            router.push({ name: "home" });
          },
        })),
    ];
  });

  const query = options.query ?? ref("");
  const active = ref(0);

  // "кофе 30000", "обед 12 eur", "такси 500 нал": with an amount, an
  // operation to record.
  const written = computed(() => read(query.value, known()));
  const isEntry = computed(() => !!written.value.amount);

  // What is looked for among operations: the words of an entry without its
  // amount, else all that was typed.
  const searchText = computed(() =>
    isEntry.value ? written.value.description : query.value.trim(),
  );

  // Operations with the text, asked of the server after a pause in typing: the
  // latest few, what all of them come to and what this month's do, and what an
  // operation written so likely is. An answer to older text is dropped.
  const found = ref<Found | null>(null);
  let latest = 0;
  let pause: ReturnType<typeof setTimeout> | undefined;
  watch(searchText, (q) => {
    const ask = ++latest;
    clearTimeout(pause);
    if (q.length < 2) {
      found.value = null;
      return;
    }
    pause = setTimeout(async () => {
      try {
        const [transactions, all, month, hints] = await Promise.all([
          findTransactions(q, 5),
          transactionTotals({ q }),
          transactionTotals({ q, ...monthRange(localDate().slice(0, 7)) }),
          hintsFor(q, fromWords(q, context()) ?? {}),
        ]);
        if (ask === latest) found.value = { q, transactions, all, month, hints };
      } catch {
        if (ask === latest) found.value = null;
      }
    }, 200);
  });
  const answer = computed(() => (found.value?.q === searchText.value ? found.value : null));

  function transactionItem(group: string, tx: Transaction): Item {
    const row = toRow(tx);
    const categories = row.categoryIds.map(categoryName).filter(Boolean).join(", ");
    return {
      group,
      label: row.description ?? (categories || t(`type.${row.type}`)),
      hint: [formatDay(row.date, locale.value), row.account].filter(Boolean).join(" · "),
      money: row.money,
      run: () => {
        noteUse(`search:${searchText.value}`);
        router.push({ name: "transactions", query: { op: tx.id } });
      },
    };
  }

  // "кофе 30000" is an entry whatever it is; a word alone only when something
  // tells what it would be ("зарплата", "кофе" written before). The likeliest
  // account is shown with why it was chosen and what will be left on it; when
  // the choice is not sure, the next one is offered too. Recording opens the
  // form filled.
  function entryItems(): Item[] {
    const draft = draftFrom(written.value, answer.value?.hints ?? null, {}, context());
    if (!draft.amount && !(draft.kind !== "transfer" && draft.kind !== "debt" && draft.known))
      return [];
    const item = (accountId: string | null, label: string, hint: string[]): Item => {
      const account = store.accounts.find((a) => a.id === accountId);
      const amount = signed(draft);
      return {
        key: `write:${draft.kind}`,
        group: t("palette.write"),
        label,
        hint: [...hint, leftText(draft, accountId)].filter(Boolean).join(" · ") || undefined,
        money: amount && account ? { amount, currency: account.currency } : undefined,
        stay: !!record,
        // The form opens on the account of this row, the likeliest or the other.
        run: () =>
          record
            ? record(draft.kind)
            : openEntry(draft.kind, { ...prefillOf(draft), ...(accountId ? { accountId } : {}) }),
      };
    };
    const title = `${t(`type.${draft.kind}`)}${draft.description ? `: ${draft.description}` : ""}`;

    if (draft.kind === "transfer" || draft.kind === "debt")
      return [item(accountOf(draft), title, [whereText(draft)])];
    const withReason = (accountId: string | null, reason: Reason | null) => {
      const why = reasonText(reason);
      return why ? `${accountName(accountId)}, ${why}` : accountName(accountId);
    };
    const other = draft.alternative;
    return [
      item(draft.accountId, title, [
        categoryName(draft.categoryId) ?? "",
        withReason(draft.accountId, draft.reason),
      ]),
      ...(other
        ? [
            item(
              other.accountId,
              t("palette.or_account", { account: accountName(other.accountId) }),
              [categoryName(draft.categoryId) ?? "", withReason(other.accountId, other.reason)],
            ),
          ]
        : []),
    ];
  }

  // Payments whose day has come, to confirm: the operations page has them.
  const dueItems = computed<Item[]>(() =>
    dueNow().map((d) => ({
      group: t("due.title"),
      label: dueTitle(d),
      hint: formatDay(d.due_on, locale.value),
      money: d.recurring.amount
        ? {
            amount: d.recurring.type === "income" ? d.recurring.amount : negate(d.recurring.amount),
            currency: d.recurring.currency,
          }
        : undefined,
      run: go({ name: "transactions" }),
    })),
  );

  // What one went to lately that the sidebar does not hold: searches,
  // categories, settings sections. A search typed again, in place.
  const recentItems = computed<Item[]>(() => {
    const named = items.value.filter(
      (i) => i.key?.startsWith("category:") || i.key?.startsWith("settings:"),
    );
    const searches = Object.keys(uses)
      .filter((key) => key.startsWith("search:"))
      .map((key) => ({
        key,
        group: "",
        label: key.slice("search:".length),
        icon: true,
        stay: true,
        run: () => (query.value = key.slice("search:".length)),
      }));
    return [...searches, ...named]
      .filter((i) => useScore(i.key!) > 0)
      .toSorted((a, b) => useScore(b.key!) - useScore(a.key!))
      .slice(0, 5)
      .map((i) => ({ ...i, group: t("palette.recent") }));
  });

  // Opened empty: recent places the sidebar does not have, if any, then
  // recording and payments waiting for today. Typed:
  // an entry to record, if it reads as one (a word alone, after the names);
  // names with every typed word
  // (either layout), those starting with it first, then the often used; then
  // the operations with the text and the way to all of them, when there are
  // more than shown.
  const shown = computed<Item[]>(() => {
    const q = query.value.trim();
    if (!q)
      return offers ? offers(q) : [...recentItems.value, ...writeItems.value, ...dueItems.value];
    const rank = (i: Item) => (startsWith(i.label, q) ? 1000 : 0) + (i.key ? useScore(i.key) : 0);
    const named = items.value
      .filter((i) => matches(text(i), q))
      .toSorted((a, b) => rank(b) - rank(a));
    const result = answer.value;
    const group = result ? foundSentence(result) : "";
    // With an amount it is surely to record, first; a word alone may be a
    // search, so in ⌘K the record comes after the names. The home field is
    // for recording, so there it is first anyway.
    const write = entryItems();
    const writeFirst = isEntry.value || !!record;
    return [
      ...(offers?.(q) ?? []),
      ...(writeFirst ? write : []),
      ...named,
      ...(writeFirst ? [] : write),
      ...(result?.transactions.map((tx) => transactionItem(group, tx)) ?? []),
      ...(result && result.all.count > result.transactions.length
        ? [
            {
              group,
              label: t("palette.all_found", { n: result.all.count }),
              run: () => {
                noteUse(`search:${result.q}`);
                router.push({ name: "transactions", query: { q: result.q, period: "all" } });
              },
            },
          ]
        : []),
    ];
  });

  // Nothing by name, and the server found nothing either (or was not asked).
  const nothing = computed(
    () =>
      !!query.value.trim() &&
      shown.value.length === 0 &&
      (searchText.value.length < 2 || !!answer.value),
  );
  watch(query, () => (active.value = 0));

  // Headings where the group changes, as the list is shown.
  const rows = computed(() =>
    shown.value.map((item, i) => ({
      item,
      i,
      heading: i === 0 || shown.value[i - 1]!.group !== item.group ? item.group : null,
    })),
  );

  // The chosen row is kept in view, within the field's own list.
  async function move(by: number, within: Element | null) {
    const n = shown.value.length;
    if (!n) return;
    active.value = (active.value + by + n) % n;
    await nextTick();
    within?.querySelector(".palette-item.on")?.scrollIntoView({ block: "nearest" });
  }

  function run(item: Item | undefined) {
    if (!item) return;
    if (item.stay) {
      item.run();
      return;
    }
    done();
    if (item.key?.startsWith("write:")) noteUse(item.key);
    item.run();
  }

  function onKey(event: KeyboardEvent) {
    if (event.isComposing) return;
    const within = event.currentTarget as Element | null;
    if (event.key === "ArrowDown") move(1, within);
    else if (event.key === "ArrowUp") move(-1, within);
    else if (event.key === "Enter") run(shown.value[active.value]);
    else return;
    event.preventDefault();
  }

  return {
    query,
    active,
    shown,
    rows,
    nothing,
    run,
    onKey,
    recentItems,
    writeItems,
    dueItems,
  };
}
