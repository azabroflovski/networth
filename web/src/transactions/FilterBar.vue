<script setup lang="ts">
import { PhMagnifyingGlass, PhPlus } from "@phosphor-icons/vue";
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from "vue";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import PeriodSwitch from "@/period/PeriodSwitch.vue";
import { usePeriod } from "@/period/period";
import { useRoute } from "vue-router";
import UiChip from "@/ui/UiChip.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import { accountOptions, categoryOptions } from "./options";
import { type FilterKey, SORTS, TYPES, useFilters } from "./filters";

// The list's narrowing as a row of soft chips over it: the search (a chip
// that opens into a field), what the page puts after it (the feed's month),
// the filters chosen, each by its choice with a cross, and "+ Фильтр" for
// another, its menu by kind; the order as words at the row's end. Account pages already show
// one account: they filter without it.
// `periodFilter`: the period is a filter (the operations' feed): its chip
// says "Всё время" for the feed, and a chosen period has a cross back to it;
// else (a report, an account) a period is always chosen.
const props = defineProps<{ withAccount?: boolean; periodFilter?: boolean }>();
const route = useRoute();
const { setAllTime } = usePeriod();
const periodChosen = computed(
  () => typeof route.query.from === "string" && typeof route.query.to === "string",
);

const { filters, sort, set, clear } = useFilters();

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

// The kinds not chosen yet, each a submenu of its choices.
const addMenu = computed<MenuItem[]>(() =>
  menus.value
    .filter((m) => !m.selected)
    .map((m) => ({ label: m.label, items: m.items, empty: m.empty })),
);

const sorts = computed<MenuItem[]>(() =>
  SORTS.map((value) => ({
    label: t(`sort.${value}`),
    checked: sort.value === value,
    select: () => set("sort", value === "date" ? null : value),
  })),
);

// Typing searches after a pause, not on every key.
const search = ref(filters.value.q ?? "");
// How many are set: past one, a way to take them all off.
const setCount = computed(
  () => menus.value.filter((m) => m.selected).length + (search.value ? 1 : 0),
);
function clearSearch() {
  search.value = "";
  searching.value = false;
}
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
  <div class="filters">
    <PeriodSwitch v-if="!periodFilter" allow-all-time />
    <div class="chips">
      <UiChip :selected="!!search" @clear="clearSearch">
        <input
          v-if="searching"
          ref="input"
          v-model="search"
          type="search"
          :placeholder="t('filter.search')"
          :aria-label="t('filter.search')"
          @keydown.esc="onEsc"
          @blur="closeIfEmpty"
        />
        <button v-else type="button" v-tip="t('filter.search_hint')" @click="openSearch">
          <PhMagnifyingGlass />{{ t("filter.search") }}
        </button>
      </UiChip>
      <PeriodSwitch
        v-if="periodFilter"
        allow-all-time
        feed
        :clearable="periodChosen"
        @clear="setAllTime"
      />
      <template v-for="menu in menus" :key="menu.key">
        <UiChip v-if="menu.selected" selected @clear="set(menu.key, null)">
          <UiMenu :items="menu.items" :empty="menu.empty">
            <template #trigger>
              <button type="button">{{ menu.selected }}</button>
            </template>
          </UiMenu>
        </UiChip>
      </template>
      <UiChip v-if="addMenu.length">
        <UiMenu :items="addMenu">
          <template #trigger>
            <button type="button"><PhPlus />{{ t("filter.add") }}</button>
          </template>
        </UiMenu>
      </UiChip>
      <button v-if="setCount > 1" type="button" class="reset" @click="(clear(), clearSearch())">
        {{ t("filter.reset") }}
      </button>
    </div>
    <UiMenu :items="sorts" align="end" trigger="text" caret class="sort">
      {{ t(`sort.${sort}`) }}
    </UiMenu>
  </div>
</template>

<style scoped>
/* One row: the chips scroll sideways when they do not fit, the order stays
   at the end. The tools, then clear air before the data under them. */
.filters {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  margin-bottom: var(--space-6);
}
.chips {
  display: flex;
  flex: 1;
  align-items: center;
  gap: var(--space-2);
  min-width: 0;
  overflow-x: auto;
  scrollbar-width: none;
}
/* Cut off at the end, the row fades out: there is more to scroll to. */
.chips:has(> :nth-child(5)) {
  mask-image: linear-gradient(to right, #000 calc(100% - 24px), transparent);
}
.chips::-webkit-scrollbar {
  display: none;
}
.reset {
  flex: none;
  padding: 0 var(--space-1);
  border: 0;
  background: none;
  color: var(--muted);
  font: inherit;
  cursor: pointer;
}
.reset:hover {
  color: var(--fg);
}
.sort {
  flex: none;
  color: var(--secondary);
  white-space: nowrap;
}
</style>
