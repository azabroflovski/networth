<script setup lang="ts">
import { PhCaretDown, PhMagnifyingGlass, PhPlus, PhX } from "@phosphor-icons/vue";
import { computed, ref, watch } from "vue";
import { store } from "@/data";
import { newAccountDialog } from "@/NewAccountDialog.vue";
import { t } from "@/i18n";
import PeriodSwitch from "@/PeriodSwitch.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import { accountOptions, categoryOptions } from "./options";
import { type FilterKey, SORTS, TYPES, useFilters } from "./filters";

// Account pages already show one account: they filter without it.
const props = defineProps<{ withAccount?: boolean }>();

const { filters, active, sort, set, clear } = useFilters();

const choices = (key: FilterKey, options: { value: string; label: string }[]): MenuItem[] =>
  options.map((o) => ({
    label: o.label,
    checked: filters.value[key] === o.value,
    select: () => set(key, filters.value[key] === o.value ? null : o.value),
  }));

const menus = computed(() => {
  const list: {
    key: FilterKey;
    label: string;
    items: MenuItem[];
    selected?: string;
    empty?: string;
  }[] = [
    {
      key: "category",
      label: t("filter.category"),
      items: [
        { heading: t("filter.expenses") },
        ...choices("category", categoryOptions("expense")),
        { heading: t("filter.income") },
        ...choices("category", categoryOptions("income")),
      ],
      selected: [...categoryOptions("expense"), ...categoryOptions("income")].find(
        (o) => o.value === filters.value.category,
      )?.label,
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
      selected: store.accounts.find((a) => a.id === filters.value.account)?.name,
    });
    // No accounts yet: the menu offers to add one rather than opening blank.
    const accounts = list.at(-1)!;
    if (!accounts.items.length)
      accounts.items = [
        { heading: t("filter.no_accounts") },
        {
          label: t("account.new_title"),
          icon: PhPlus,
          select: () => (newAccountDialog.open = true),
        },
      ];
  }
  return list;
});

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
  },
);
</script>

<template>
  <div class="filters">
    <PeriodSwitch allow-all-time />
    <label class="search">
      <PhMagnifyingGlass class="search-icon" />
      <input
        v-model="search"
        type="search"
        :placeholder="t('filter.search')"
        @keydown.esc="search = ''"
      />
    </label>
    <template v-for="menu in menus" :key="menu.key">
      <span v-if="menu.selected" class="chip">
        <UiMenu :items="menu.items" :empty="menu.empty" class="chip-label">{{
          menu.selected
        }}</UiMenu>
        <button
          type="button"
          class="chip-clear"
          v-tip="t('filter.remove')"
          @click="set(menu.key, null)"
        >
          <PhX />
        </button>
      </span>
      <UiMenu v-else :items="menu.items" :empty="menu.empty" class="add">
        {{ menu.label }} <PhCaretDown class="caret" />
      </UiMenu>
    </template>
    <button v-if="active" type="button" class="reset" @click="clear">
      {{ t("filter.reset") }}
    </button>
    <UiMenu :items="sorts" align="end" class="add sort">
      {{ t(`sort.${sort}`) }} <PhCaretDown class="caret" />
    </UiMenu>
  </div>
</template>

<style scoped>
.filters {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-2);
  margin-bottom: var(--space-4);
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
.filters :deep(.add),
.reset {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  height: var(--control-h);
  padding: 0 var(--space-2);
  border-radius: var(--radius);
  color: var(--muted);
}
.filters :deep(.add:hover),
.reset:hover {
  background: var(--hover);
  color: var(--fg);
}
.filters :deep(.sort) {
  margin-left: auto;
}
.caret {
  font-size: 12px;
}
.chip {
  display: inline-flex;
  align-items: center;
  height: var(--control-h);
  border: 1px solid var(--rule-strong);
  border-radius: var(--radius);
}
.chip :deep(.chip-label) {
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
.reset {
  border: 0;
  background: none;
  font: inherit;
  cursor: pointer;
}
</style>
