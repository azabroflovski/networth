<script setup lang="ts">
import { PhMagnifyingGlass } from "@phosphor-icons/vue";
import { DialogContent, DialogOverlay, DialogPortal, DialogRoot, DialogTitle } from "reka-ui";
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from "vue";
import { type RouteLocationNormalized, type RouteLocationRaw, useRouter } from "vue-router";
import { isOpenOwn } from "@/accounts";
import type { Transaction, TransactionTotals } from "@/api/types";
import { exponentOf, findTransactions, store, transactionTotals } from "@/data";
import { formatDay, localDate, monthRange } from "@/dates";
import { locale, t } from "@/i18n";
import { formatAmount, isZero, negate } from "@/money";
import { newAccountDialog } from "@/NewAccountDialog.vue";
import { accountLabel, categoryName } from "@/operations/options";
import { formOf, sides, toRow } from "@/operations/rows";
import { entryPrefill } from "@/operations/prefill";
import { KINDS } from "@/operations/form";
import { PAGES } from "@/pages";
import { dueTitle } from "@/recurring/targets";
import { selectWorkspace, session } from "@/session";
import { SECTIONS } from "@/settings/sections";
import { matches, normalize, parseEntry, startsWith } from "@/search";
import UiMoney from "@/ui/UiMoney.vue";
import { loadUses, noteUse, palette, useScore, uses } from "./palette";

// ⌘K: record an operation, go anywhere in the app by its name, find
// operations and what they come to, without the mouse. G then a letter goes
// to a page directly.
const router = useRouter();

type Item = {
  // What the item opens, for the memory of uses; none for one-off answers.
  key?: string;
  group: string;
  label: string;
  hint?: string;
  keys?: string;
  money?: { amount: string; currency: string };
  // A search: shown with a magnifier, run in place (the palette stays open).
  icon?: boolean;
  stay?: boolean;
  run: () => void;
};

const go = (to: RouteLocationRaw) => () => router.push(to);

const parentOf = (id?: string | null) => store.categories.find((c) => c.id === id)?.name;
const text = (i: Item) => `${i.label} ${i.hint ?? ""} ${i.group}`;

const writeItems = computed<Item[]>(() => [
  ...KINDS.map((kind) => ({
    key: `write:${kind}`,
    group: t("palette.write"),
    label: t(`type.${kind}`),
    run: go({ name: "operations", query: { entry: kind } }),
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
        hint: parentOf(c.parent_id) ?? t(`target.${c.kind === "expense" ? "expenses" : "income"}`),
        run: go(`/categories/${c.id}`),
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
          router.push({ name: "operations" });
        },
      })),
  ];
});

// Where the app went, remembered under the same keys as the items: the
// sidebar counts as much as the palette.
function routeKey(route: RouteLocationNormalized): string | null {
  const id = route.params.id;
  if (typeof route.query.settings === "string") return `settings:${route.query.settings}`;
  if (route.name === "account") return `account:${id}`;
  if (route.name === "person") return `person:${id}`;
  if (route.name === "category") return `category:${id}`;
  return PAGES.some((p) => p.name === route.name) ? `page:${String(route.name)}` : null;
}
const note = (route: RouteLocationNormalized) => {
  const key = routeKey(route);
  if (key) noteUse(key);
};
// The page the app opened on counts too.
note(router.currentRoute.value);
const stopNoting = router.afterEach(note);
onUnmounted(stopNoting);

const query = ref("");
const active = ref(0);

// "кофе 30000": an operation to record. What it is, its category and account
// are taken from the last one written the same way, if there is one.
const entry = computed(() => parseEntry(query.value));
// What is looked for among operations: the words of an entry without its
// amount, else all that was typed.
const searchText = computed(() => entry.value?.description ?? query.value.trim());

// Operations with the text, asked of the server after a pause in typing: the
// latest few, what all of them come to and what this month's do. An answer
// to older text is dropped.
type Found = {
  q: string;
  transactions: Transaction[];
  all: TransactionTotals;
  month: TransactionTotals;
};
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
      const [transactions, all, month] = await Promise.all([
        findTransactions(q, 5),
        transactionTotals({ q }),
        transactionTotals({ q, ...monthRange(localDate().slice(0, 7)) }),
      ]);
      if (ask === latest) found.value = { q, transactions, all, month };
    } catch {
      if (ask === latest) found.value = null;
    }
  }, 200);
});
const answer = computed(() => (found.value?.q === searchText.value ? found.value : null));

function operationItem(group: string, tx: Transaction): Item {
  const row = toRow(tx);
  const categories = row.categoryIds.map(categoryName).filter(Boolean).join(", ");
  return {
    group,
    label: row.description ?? (categories || t(`type.${row.type}`)),
    hint: [formatDay(row.date, locale.value), row.account].filter(Boolean).join(" · "),
    money: row.money,
    run: () => {
      noteUse(`search:${searchText.value}`);
      router.push({ name: "operations", query: { op: tx.id } });
    },
  };
}

const moneyText = (amount: string, currency: string) =>
  `${formatAmount(amount, exponentOf(currency), locale.value, currency)} ${currency}`;

// What was spent, or what came in when nothing was.
function sums(totals: TransactionTotals) {
  const spent = totals.currencies.filter((c) => !isZero(c.spent));
  return spent.length
    ? spent.map((c) => moneyText(c.spent, c.currency))
    : totals.currencies
        .filter((c) => !isZero(c.received))
        .map((c) => moneyText(c.received, c.currency));
}

// What the found operations come to, said once above them: how many, what
// was spent (or came in, if nothing was spent), and this month's part.
function foundSentence({ all, month }: Found) {
  const spentAll = all.currencies.some((c) => !isZero(c.spent));
  const total = sums(all).join(", ");
  const now = month.count && month.count < all.count ? sums(month).join(", ") : "";
  return [
    t("found.count", { n: all.count }),
    total && `${spentAll ? t("found.spent") : t("found.received")} ${total}`,
    now && `${t("palette.this_month")} ${now}`,
  ]
    .filter(Boolean)
    .join(" · ");
}

// The record an entry would make, from the last operation written the same
// way: its kind (an expense or an income), category and account.
function guess(description: string) {
  const want = normalize(description);
  const like = answer.value?.transactions.find(
    (tx) => normalize(tx.description ?? "") === want && ["expense", "income"].includes(formOf(tx)),
  );
  if (!like) return null;
  const row = toRow(like);
  const own = sides(like.entries).find((side) => side.type !== "person");
  const account = store.accounts.find((a) => a.id === own?.accountId && isOpenOwn(a));
  return {
    description: like.description ?? description,
    kind: row.type as "expense" | "income",
    categoryId: row.categoryIds[0] ?? null,
    account: account ?? null,
  };
}

function entryItem(e: { description: string; amount: string }): Item {
  const like = guess(e.description);
  const kind = like?.kind ?? "expense";
  const places = like ? [categoryName(like.categoryId), like.account?.name] : [];
  // Written as last time: "Кофе", not "кофе".
  const description = like?.description ?? e.description;
  return {
    key: `write:${kind}`,
    group: t("palette.write"),
    label: `${t(`type.${kind}`)}: ${description}`,
    hint: places.filter(Boolean).join(" · ") || undefined,
    money: like?.account
      ? { amount: kind === "expense" ? `-${e.amount}` : e.amount, currency: like.account.currency }
      : undefined,
    run: () => {
      entryPrefill.value = {
        description,
        amount: e.amount,
        ...(like?.categoryId ? { categoryId: like.categoryId } : {}),
        ...(like?.account ? { accountId: like.account.id } : {}),
      };
      router.push({ name: "operations", query: { entry: kind } });
    },
  };
}

// Payments whose day has come, to confirm: the operations page has them.
const dueItems = computed<Item[]>(() =>
  store.due
    .filter((d) => d.due_on <= localDate())
    .map((d) => ({
      group: t("due.title"),
      label: dueTitle(d),
      hint: formatDay(d.due_on, locale.value),
      money: d.recurring.amount
        ? {
            amount: d.recurring.type === "income" ? d.recurring.amount : negate(d.recurring.amount),
            currency: d.recurring.currency,
          }
        : undefined,
      run: go({ name: "operations" }),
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

// Opened empty: recording first, payments waiting for today, then recent
// places the sidebar does not have. Typed:
// an entry to record, if it reads as one; names with every typed word
// (either layout), those starting with it first, then the often used; then
// the operations with the text and the way to all of them, when there are
// more than shown.
const shown = computed<Item[]>(() => {
  const q = query.value.trim();
  if (!q) return [...writeItems.value, ...dueItems.value, ...recentItems.value];
  const rank = (i: Item) => (startsWith(i.label, q) ? 1000 : 0) + (i.key ? useScore(i.key) : 0);
  const named = items.value
    .filter((i) => matches(text(i), q))
    .toSorted((a, b) => rank(b) - rank(a));
  const result = answer.value;
  const group = result ? foundSentence(result) : "";
  return [
    ...(entry.value ? [entryItem(entry.value)] : []),
    ...named,
    ...(result?.transactions.map((tx) => operationItem(group, tx)) ?? []),
    ...(result && result.all.count > result.transactions.length
      ? [
          {
            group,
            label: t("palette.all_found", { n: result.all.count }),
            run: () => {
              noteUse(`search:${result.q}`);
              router.push({ name: "operations", query: { q: result.q, period: "all" } });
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

const list = ref<HTMLElement>();
async function move(by: number) {
  const n = shown.value.length;
  if (!n) return;
  active.value = (active.value + by + n) % n;
  await nextTick();
  list.value?.querySelector(".palette-item.on")?.scrollIntoView({ block: "nearest" });
}

function run(item: Item | undefined) {
  if (!item) return;
  if (item.stay) {
    item.run();
    return;
  }
  palette.open = false;
  if (item.key?.startsWith("write:")) noteUse(item.key);
  item.run();
}

function onKey(event: KeyboardEvent) {
  if (event.isComposing) return;
  if (event.key === "ArrowDown") move(1);
  else if (event.key === "ArrowUp") move(-1);
  else if (event.key === "Enter") run(shown.value[active.value]);
  else return;
  event.preventDefault();
}

watch(
  () => palette.open,
  (open) => {
    if (!open) return;
    loadUses();
    query.value = "";
    active.value = 0;
  },
);

// ⌘K (Ctrl+K) from anywhere, fields too; G then a page's letter from outside
// a field, within a second.
let gAt = 0;
function onGlobalKey(event: KeyboardEvent) {
  if ((event.metaKey || event.ctrlKey) && event.code === "KeyK") {
    event.preventDefault();
    palette.open = !palette.open;
    return;
  }
  if (event.metaKey || event.ctrlKey || event.altKey || palette.open) return;
  const target = event.target as HTMLElement;
  if (target.closest("input, textarea, select, [contenteditable], [role=dialog]")) return;
  if (event.code === "KeyG") {
    gAt = Date.now();
    return;
  }
  // By the key's place, so a Russian layout works too.
  const page = PAGES.find((p) => `Key${p.key}` === event.code);
  if (page && Date.now() - gAt < 1000) {
    gAt = 0;
    event.preventDefault();
    event.stopImmediatePropagation();
    router.push({ name: page.name });
  }
}
onMounted(() => window.addEventListener("keydown", onGlobalKey, { capture: true }));
onUnmounted(() => window.removeEventListener("keydown", onGlobalKey, { capture: true }));
</script>

<template>
  <DialogRoot v-model:open="palette.open">
    <DialogPortal>
      <DialogOverlay class="ui-dialog-overlay" />
      <DialogContent class="palette" :aria-describedby="undefined" @keydown="onKey">
        <DialogTitle class="palette-title">{{ t("palette.title") }}</DialogTitle>
        <label class="palette-search">
          <PhMagnifyingGlass class="palette-icon" />
          <input
            v-model="query"
            :placeholder="t('palette.placeholder')"
            :aria-label="t('palette.title')"
            role="combobox"
            aria-expanded="true"
            aria-controls="palette-list"
            :aria-activedescendant="shown.length ? `palette-option-${active}` : undefined"
            autocomplete="off"
            spellcheck="false"
          />
        </label>
        <div id="palette-list" ref="list" class="palette-list" role="listbox">
          <p v-if="nothing" class="palette-nothing">{{ t("palette.nothing") }}</p>
          <template v-for="row in rows" :key="row.i">
            <p v-if="row.heading" class="palette-heading">{{ row.heading }}</p>
            <button
              type="button"
              :id="`palette-option-${row.i}`"
              role="option"
              class="palette-item"
              :class="{ on: row.i === active }"
              :aria-selected="row.i === active"
              tabindex="-1"
              @mousemove="active = row.i"
              @click="run(row.item)"
            >
              <PhMagnifyingGlass v-if="row.item.icon" class="palette-search-icon" />
              <span class="palette-label">{{ row.item.label }}</span>
              <span v-if="row.item.hint" class="palette-hint">{{ row.item.hint }}</span>
              <UiMoney
                v-if="row.item.money"
                class="palette-money"
                :value="row.item.money.amount"
                :currency="row.item.money.currency"
                :exponent="exponentOf(row.item.money.currency)"
                signed
              />
              <kbd v-if="row.item.keys">{{ row.item.keys }}</kbd>
            </button>
          </template>
        </div>
        <p v-if="!query.trim()" class="palette-tip">{{ t("palette.tip") }}</p>
      </DialogContent>
    </DialogPortal>
  </DialogRoot>
</template>

<style>
/* Unscoped: content is portalled to body. The overlay is the dialogs' own. */
.palette {
  position: fixed;
  top: 15vh;
  left: 50%;
  z-index: 21;
  display: flex;
  flex-direction: column;
  width: min(560px, calc(100vw - 32px));
  max-height: 60vh;
  translate: -50% 0;
  border: 1px solid var(--rule-strong);
  border-radius: var(--radius);
  background: var(--raised);
  color: var(--fg);
  outline: none;
}
.palette-title {
  position: absolute;
  width: 1px;
  height: 1px;
  overflow: hidden;
  clip-path: inset(50%);
}
.palette-search {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  padding: 0 var(--space-4);
  border-bottom: 1px solid var(--rule);
}
.palette-icon {
  flex: none;
  color: var(--muted);
}
.palette-search input {
  flex: 1;
  min-width: 0;
  height: 48px;
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  font-size: var(--text-lg);
  outline: none;
}
.palette-list {
  overflow-y: auto;
  padding: var(--space-1) var(--space-2) var(--space-2);
}
.palette-search-icon {
  flex: none;
  color: var(--muted);
}
.palette-tip {
  margin: 0;
  padding: var(--space-2) var(--space-4);
  border-top: 1px solid var(--rule);
  color: var(--muted);
  font-size: var(--text-sm);
}
.palette-nothing {
  margin: 0;
  padding: var(--space-3) var(--space-2);
  color: var(--muted);
}
.palette-heading {
  margin: 0;
  padding: var(--space-2) var(--space-2) var(--space-1);
  color: var(--muted);
  font-size: var(--text-sm);
}
.palette-item {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  width: 100%;
  padding: 6px var(--space-2);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: inherit;
  font: inherit;
  text-align: left;
  cursor: default;
}
.palette-item.on {
  background: var(--hover);
}
.palette-label {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.palette-hint {
  flex: 1;
  color: var(--muted);
  font-size: var(--text-sm);
  white-space: nowrap;
}
.palette-item kbd,
.palette-money {
  flex: none;
  margin-left: auto;
}
</style>
