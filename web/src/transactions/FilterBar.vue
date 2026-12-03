<script setup lang="ts">
import { PhMagnifyingGlass, PhSlidersHorizontal, PhX } from "@phosphor-icons/vue";
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from "vue";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import PeriodSwitch from "@/period/PeriodSwitch.vue";
import { type Preset, preset, usePeriod } from "@/period/period";
import { localDate } from "@/lib/dates";
import { useRoute } from "vue-router";
import UiChip from "@/ui/UiChip.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import { accountOptions, categoryOptions } from "./options";
import { type FilterKey, SORTS, TYPES, useFilters } from "./filters";

// The list's narrowing, in the line of the page's title (the slot): a round
// search button and "Фильтры" beside it, large and soft (ui-tool); the page's
// own tools after them (slot `tools`). The search opens
// into a field in the title's place (a click, or / from anywhere), and
// stays open while it has text. "Фильтры" is a menu of what to narrow by
// (the period, category, tag, type, account; the order last). What is
// chosen shows under the line as chips, each with a cross; nothing chosen,
// nothing there. Account pages already show one account: they filter
// without it.
// `periodFilter`: the period is a filter (the operations' feed): chosen, a
// chip with arrows and a cross back to the feed; else a period is always
// chosen, its switch first under the field.
const props = defineProps<{ withAccount?: boolean; periodFilter?: boolean }>();
const route = useRoute();
const { set: setPeriod, setAllTime } = usePeriod();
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

// Ready periods; other dates open the chip's calendar.
const PRESETS: Preset[] = ["this_month", "last_month", "this_week", "this_year", "last_year"];
const periodSwitch = ref<InstanceType<typeof PeriodSwitch>>();
const periodMenu = computed(() => [
  ...PRESETS.map((name) => ({
    label: t(`period.${name}`),
    select: () => setPeriod(preset(name, localDate())),
  })),
  {
    label: t("filter.dates"),
    select: async () => {
      setPeriod(preset("this_month", localDate()));
      await nextTick();
      periodSwitch.value?.pick();
    },
  },
]);

const sorts = computed<MenuItem[]>(() =>
  SORTS.map((value) => ({
    label: t(`sort.${value}`),
    checked: sort.value === value,
    select: () => set("sort", value === "date" ? null : value),
  })),
);

// What to narrow by, the kinds not chosen yet; the order last.
const filterMenu = computed<MenuItem[]>(() => [
  ...(props.periodFilter && !periodChosen.value
    ? [{ label: t("filter.period"), items: periodMenu.value }]
    : []),
  ...menus.value
    .filter((m) => !m.selected)
    .map((m) => ({ label: m.label, items: m.items, empty: m.empty })),
  "separator" as const,
  { heading: t("filter.order") },
  ...sorts.value,
]);

// Typing searches after a pause, not on every key.
const search = ref(filters.value.q ?? "");
// The chips under the field: how many, for "Фильтры · N" and, past one, a
// way to take them all off.
const chipCount = computed(
  () =>
    menus.value.filter((m) => m.selected).length +
    (props.periodFilter && periodChosen.value ? 1 : 0) +
    (sort.value !== "date" ? 1 : 0),
);
function resetAll() {
  clear();
  closeSearch();
  if (props.periodFilter && periodChosen.value) setAllTime();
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

// The search: a button until wanted; with text in it, it stays open.
const searching = ref(!!search.value);
const input = ref<HTMLInputElement>();
async function openSearch() {
  searching.value = true;
  await nextTick();
  input.value?.focus();
}
function closeSearch() {
  search.value = "";
  searching.value = false;
}
function closeIfEmpty() {
  if (!search.value.trim()) searching.value = false;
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
    <div class="line">
      <label v-if="searching" class="search">
        <PhMagnifyingGlass class="glass" />
        <input
          ref="input"
          v-model="search"
          type="search"
          :placeholder="t('filter.find')"
          :aria-label="t('filter.search')"
          @keydown.esc="closeSearch"
          @blur="closeIfEmpty"
        />
        <button type="button" class="close" :aria-label="t('filter.reset')" @click="closeSearch">
          <PhX />
        </button>
      </label>
      <template v-else>
        <div class="lead"><slot /></div>
        <button
          type="button"
          class="ui-tool round"
          :aria-label="t('filter.search')"
          v-tip="t('filter.search_hint')"
          @click="openSearch"
        >
          <PhMagnifyingGlass />
        </button>
      </template>
      <UiMenu :items="filterMenu" align="end">
        <template #trigger>
          <button type="button" class="ui-tool">
            <PhSlidersHorizontal />{{ t("filter.title")
            }}<template v-if="chipCount"> · {{ chipCount }}</template>
          </button>
        </template>
      </UiMenu>
      <slot name="tools" />
    </div>
    <div v-if="!periodFilter || chipCount" class="chips">
      <PeriodSwitch v-if="!periodFilter" allow-all-time />
      <PeriodSwitch
        v-else-if="periodChosen"
        ref="periodSwitch"
        allow-all-time
        feed
        clearable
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
      <UiChip v-if="sort !== 'date'" selected @clear="set('sort', null)">
        <UiMenu :items="sorts">
          <template #trigger>
            <button type="button">{{ t(`sort.${sort}`) }}</button>
          </template>
        </UiMenu>
      </UiChip>
      <button v-if="chipCount > 1" type="button" class="reset" @click="resetAll">
        {{ t("filter.reset") }}
      </button>
    </div>
  </div>
</template>

<style scoped>
/* The title's line with the tools, then what is chosen; air before the
   list. */
.filters {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
  margin-bottom: var(--space-5);
}
.line {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  min-height: 44px;
}
.lead {
  flex: 1;
  min-width: 0;
}
/* The search open, in the title's place: the same pill, wide. */
.search {
  display: flex;
  flex: 1;
  align-items: center;
  gap: var(--space-2);
  min-width: 0;
  height: 44px;
  padding: 0 var(--space-2) 0 var(--space-4);
  border-radius: 999px;
  background: var(--tile);
  cursor: text;
}
.glass {
  flex: none;
  width: 20px;
  height: 20px;
  color: var(--muted);
}
input {
  flex: 1;
  min-width: 0;
  padding: 0;
  border: 0;
  outline: 0;
  background: none;
  color: var(--fg);
  font: inherit;
  font-size: var(--text);
}
input::placeholder {
  color: var(--muted);
}
input::-webkit-search-cancel-button {
  display: none;
}
.close {
  display: inline-flex;
  flex: none;
  align-items: center;
  justify-content: center;
  width: 32px;
  height: 32px;
  border: 0;
  border-radius: 999px;
  background: none;
  color: var(--muted);
  cursor: pointer;
}
.close:hover {
  background: var(--tile-hover);
  color: var(--fg);
}
.chips {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-2);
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
</style>
