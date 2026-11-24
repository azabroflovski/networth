<script setup lang="ts">
import { PhArrowsDownUp, PhFunnelSimple, PhMagnifyingGlass, PhX } from "@phosphor-icons/vue";
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from "vue";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import PeriodSwitch from "@/period/PeriodSwitch.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import { accountOptions, categoryOptions } from "./options";
import { type FilterKey, SORTS, TYPES, useFilters } from "./filters";

// Account pages already show one account: they filter without it.
const props = defineProps<{ withAccount?: boolean }>();

const { filters, active, sort, set, clear } = useFilters();

type Choice = Exclude<MenuItem, "separator" | { items: unknown }>;
const choices = (key: FilterKey, options: { value: string; label: string }[]): Choice[] =>
  options.map((o) => ({
    label: o.label,
    checked: filters.value[key] === o.value,
    select: () => set(key, filters.value[key] === o.value ? null : o.value),
  }));

const menus = computed(() => {
  const list: {
    key: FilterKey;
    label: string;
    items: Choice[];
    selected?: string;
    empty?: string;
  }[] = [
    {
      key: "category",
      label: t("filter.category"),
      items: [
        // Income or spending put in no category, to sort them out.
        ...choices("category", [{ value: "none", label: t("transaction.no_category") }]),
        { heading: t("filter.expenses") },
        ...choices("category", categoryOptions("expense")),
        { heading: t("filter.income") },
        ...choices("category", categoryOptions("income")),
      ],
      selected: [
        { value: "none", label: t("transaction.no_category") },
        ...categoryOptions("expense"),
        ...categoryOptions("income"),
      ].find((o) => o.value === filters.value.category)?.label,
    },
    {
      key: "tag",
      label: t("filter.tag"),
      items: choices(
        "tag",
        store.tags.map((tag) => ({ value: tag.id, label: `#${tag.name}` })),
      ),
      selected: store.tags.find((tag) => tag.id === filters.value.tag)?.name,
      empty: t("filter.no_tags"),
    },
  ];
  const types = TYPES.map((type) => ({ value: type, label: t(`filter.type.${type}`) }));
  list.push({
    key: "type",
    label: t("filter.type"),
    items: choices("type", types),
    selected: types.find((o) => o.value === filters.value.type)?.label,
  });
  if (props.withAccount) {
    list.push({
      key: "account",
      label: t("filter.account"),
      items: choices("account", accountOptions.value),
      selected: accountOptions.value.find((o) => o.value === filters.value.account)?.label,
      empty: t("filter.no_accounts"),
    });
  }
  return list;
});

// The filters are in one menu, each its own submenu; the ones set show as
// chips beside it, so a shorter list always says why.
const filterMenu = computed<MenuItem[]>(() => [
  ...menus.value.map((m) => ({
    label: m.label,
    value: m.selected,
    items: m.items,
    empty: m.empty,
  })),
  ...(active.value
    ? (["separator", { label: t("filter.reset"), select: clear }] as MenuItem[])
    : []),
]);
const setCount = computed(() => menus.value.filter((m) => m.selected).length);

const sorts = computed<MenuItem[]>(() =>
  SORTS.map((value) => ({
    label: t(`sort.${value}`),
    checked: sort.value === value,
    select: () => set("sort", value === "date" ? null : value),
  })),
);

// Typing searches after a pause, not on every key.
const search = ref(filters.value.q ?? "");
let timer: ReturnType<typeof setTimeout> | undefined;
watch(search, (value) => {
  clearTimeout(timer);
  timer = setTimeout(() => set("q", value.trim() || null), 300);
});
watch(
  () => filters.value.q,
  (q) => {
    if ((q ?? "") !== search.value.trim()) search.value = q ?? "";
    if (q) searching.value = true;
  },
);

// The search is a magnifier until wanted (a click, or / from anywhere out of
// a field); with text in it, it stays open.
const searching = ref(!!search.value);
const input = ref<HTMLInputElement>();
async function openSearch() {
  searching.value = true;
  await nextTick();
  input.value?.focus();
}
function closeIfEmpty() {
  if (!search.value.trim()) searching.value = false;
}
function onEsc() {
  if (search.value) search.value = "";
  else searching.value = false;
}
function onKey(event: KeyboardEvent) {
  if (event.key !== "/" || event.metaKey || event.ctrlKey || event.altKey) return;
  if ((event.target as HTMLElement).closest("input, textarea, [contenteditable]")) return;
  event.preventDefault();
  openSearch();
}
onMounted(() => window.addEventListener("keydown", onKey));
onUnmounted(() => window.removeEventListener("keydown", onKey));
</script>

<template>
  <!-- What narrows the list on the left, wrapping if it must; the order
       stays at the right. -->
  <div class="filters">
    <div class="narrow">
      <PeriodSwitch allow-all-time />
      <label v-if="searching" class="search">
        <PhMagnifyingGlass class="search-icon" />
        <input
          ref="input"
          v-model="search"
          type="search"
          :placeholder="t('filter.search')"
          @keydown.esc="onEsc"
          @blur="closeIfEmpty"
        />
      </label>
      <button
        v-else
        type="button"
        class="search-open"
        :aria-label="t('filter.search')"
        v-tip="t('filter.search_hint')"
        @click="openSearch"
      >
        <PhMagnifyingGlass />
      </button>
      <UiMenu :items="filterMenu" trigger="control" :aria-label="t('filter.title')">
        <PhFunnelSimple /> <span class="label">{{ t("filter.title") }}</span>
        <span v-if="setCount" class="count">{{ setCount }}</span>
      </UiMenu>
      <template v-for="menu in menus" :key="menu.key">
        <span v-if="menu.selected" class="chip">
          <UiMenu :items="menu.items" :empty="menu.empty">
            <template #trigger>
              <button type="button" class="chip-label">{{ menu.selected }}</button>
            </template>
          </UiMenu>
          <button
            type="button"
            class="chip-clear"
            v-tip="t('filter.remove')"
            @click="set(menu.key, null)"
          >
            <PhX />
          </button>
        </span>
      </template>
    </div>
    <span class="sort">
      <UiMenu :items="sorts" align="end" trigger="control" caret :aria-label="t(`sort.${sort}`)">
        <PhArrowsDownUp class="sort-icon" /><span class="label">{{ t(`sort.${sort}`) }}</span>
      </UiMenu>
    </span>
  </div>
</template>

<style scoped>
.filters {
  display: flex;
  align-items: flex-start;
  gap: var(--space-2);
  margin-bottom: var(--space-4);
}
.narrow {
  display: flex;
  flex: 1;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-2);
  min-width: 0;
}
.search {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  width: 240px;
  height: var(--control-h);
  padding: 0 var(--space-2);
  border: 1px solid var(--rule);
  border-radius: var(--radius);
  color: var(--muted);
}
.search:hover {
  border-color: var(--rule-strong);
}
.search:focus-within {
  border-color: var(--accent);
}
.search-icon {
  flex: none;
}
.search-open {
  display: inline-grid;
  place-items: center;
  width: var(--control-h);
  height: var(--control-h);
  padding: 0;
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  cursor: pointer;
}
.search-open:hover {
  background: var(--hover);
  color: var(--fg);
}
.search input {
  flex: 1;
  min-width: 0;
  height: 100%;
  padding: 0;
  border: 0;
  outline: none;
  background: none;
  color: var(--fg);
  font: inherit;
}
.search input::-webkit-search-cancel-button {
  display: none;
}
.sort {
  flex: none;
}
.sort-icon {
  display: none;
}
/* Narrow: the filters and the order by their icons, so they stay on the
   period's line. */
@container (max-width: 640px) {
  .label {
    display: none;
  }
  .sort-icon {
    display: block;
  }
}
.count {
  color: var(--accent);
  font-variant-numeric: tabular-nums;
}
.chip {
  display: inline-flex;
  align-items: center;
  height: var(--control-h);
  overflow: hidden;
  border: 1px solid var(--rule);
  border-radius: var(--radius);
}
.chip-label {
  height: 100%;
  padding: 0 var(--space-1) 0 var(--space-2);
}
.chip-clear {
  display: inline-grid;
  place-items: center;
  height: 100%;
  padding: 0 var(--space-2) 0 var(--space-1);
  border: 0;
  background: none;
  color: var(--muted);
  cursor: pointer;
}
.chip-clear:hover {
  color: var(--fg);
}
</style>
