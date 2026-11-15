<script setup lang="ts">
import { PhMagnifyingGlass } from "@phosphor-icons/vue";
import { DialogContent, DialogOverlay, DialogPortal, DialogRoot, DialogTitle } from "reka-ui";
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from "vue";
import { type RouteLocationRaw, useRouter } from "vue-router";
import { isOpenOwn } from "@/accounts";
import { store } from "@/data";
import { t } from "@/i18n";
import { newAccountDialog } from "@/NewAccountDialog.vue";
import { accountLabel } from "@/operations/options";
import { KINDS } from "@/operations/form";
import { selectWorkspace, session } from "@/session";
import { palette } from "./palette";

// ⌘K: anywhere in the app by its name, and the few things done most, without
// the mouse. Typed words narrow the list; text that names nothing can still
// be looked for among operations. G then a letter goes to a page directly.
const router = useRouter();

type Item = { group: string; label: string; hint?: string; keys?: string; run: () => void };

const go = (to: RouteLocationRaw) => () => router.push(to);

// The pages, with their G-keys: by the key's place, so a Russian layout
// works too.
const PAGES = [
  { name: "operations", label: "nav.operations", code: "KeyO", key: "O" },
  { name: "report", label: "nav.report", code: "KeyR", key: "R" },
  { name: "networth", label: "nav.networth", code: "KeyN", key: "N" },
  { name: "recurring", label: "nav.recurring", code: "KeyP", key: "P" },
] as const;
const SECTIONS = [
  "profile",
  "appearance",
  "sessions",
  "workspace",
  "categories",
  "tags",
  "members",
  "activity",
] as const;

const parentOf = (id?: string | null) => store.categories.find((c) => c.id === id)?.name;
const text = (i: Item) => `${i.label} ${i.hint ?? ""} ${i.group}`.toLocaleLowerCase();

const items = computed<Item[]>(() => {
  const pages = t("palette.pages");
  const write = t("palette.write");
  const accounts = t("sidebar.accounts");
  const debts = t("sidebar.debts");
  const categories = t("settings.section.categories");
  const settings = t("nav.settings");
  const workspaces = t("workspace.list");
  return [
    ...PAGES.map((p) => ({
      group: pages,
      label: t(p.label),
      keys: `G ${p.key}`,
      run: go({ name: p.name }),
    })),
    ...KINDS.map((kind) => ({
      group: write,
      label: t(`type.${kind}`),
      run: go({ name: "operations", query: { entry: kind } }),
    })),
    {
      group: write,
      label: t("account.new_title"),
      run: () => (newAccountDialog.open = true),
    },
    ...store.accounts
      .filter(isOpenOwn)
      .map((a) => ({ group: accounts, label: accountLabel(a), run: go(`/accounts/${a.id}`) })),
    // As in the sidebar: people with a debt account still open.
    ...store.people
      .filter((p) => store.accounts.some((a) => a.person_id === p.id && !a.archived_at))
      .map((p) => ({ group: debts, label: p.name, run: go(`/people/${p.id}`) })),
    ...store.categories
      .filter((c) => !c.archived_at)
      .map((c) => ({
        group: categories,
        label: c.name,
        hint: parentOf(c.parent_id) ?? t(`target.${c.kind === "expense" ? "expenses" : "income"}`),
        run: go(`/categories/${c.id}`),
      })),
    ...SECTIONS.map((section) => ({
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

const query = ref("");
const active = ref(0);

// Every typed word somewhere in the item or its group; what starts with the
// first word comes first.
const shown = computed<Item[]>(() => {
  const words = query.value.toLocaleLowerCase().split(/\s+/).filter(Boolean);
  if (!words.length) return items.value;
  const found = items.value.filter((i) => words.every((w) => text(i).includes(w)));
  const first = (i: Item) => (i.label.toLocaleLowerCase().startsWith(words[0]!) ? 0 : 1);
  const sorted = found.toSorted((a, b) => first(a) - first(b));
  const q = query.value.trim();
  return [
    ...sorted,
    {
      group: t("palette.search_group"),
      label: t("palette.search", { q }),
      run: go({ name: "operations", query: { q } }),
    },
  ];
});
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
  palette.open = false;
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
  const page = PAGES.find((p) => p.code === event.code);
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
            autocomplete="off"
            spellcheck="false"
          />
        </label>
        <div ref="list" class="palette-list" role="listbox">
          <template v-for="row in rows" :key="row.i">
            <p v-if="row.heading" class="palette-heading">{{ row.heading }}</p>
            <button
              type="button"
              role="option"
              class="palette-item"
              :class="{ on: row.i === active }"
              :aria-selected="row.i === active"
              tabindex="-1"
              @mousemove="active = row.i"
              @click="run(row.item)"
            >
              <span class="palette-label">{{ row.item.label }}</span>
              <span v-if="row.item.hint" class="palette-hint">{{ row.item.hint }}</span>
              <kbd v-if="row.item.keys">{{ row.item.keys }}</kbd>
            </button>
          </template>
        </div>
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
.palette-item kbd {
  margin-left: auto;
}
</style>
