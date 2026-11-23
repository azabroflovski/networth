<script setup lang="ts">
import { PhMagnifyingGlass } from "@phosphor-icons/vue";
import type { Item } from "./command";
import { t } from "@/lib/i18n";
import UiMoney from "@/ui/UiMoney.vue";

// What the ⌘K engine offers, as a list with headings where the group
// changes: in the palette's window and under the home page's field. The
// field keeps the focus: arrows move `active`, a click runs an item.
// `tip`: a quiet line under the list, saying what else the field can do.
defineProps<{
  rows: { item: Item; i: number; heading: string | null }[];
  active: number;
  nothing: boolean;
  tip?: string;
}>();
const emit = defineEmits<{ run: [item: Item]; hover: [i: number] }>();
</script>

<template>
  <div id="palette-list" class="palette-list" role="listbox" @mousedown.prevent>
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
        @mousemove="emit('hover', row.i)"
        @click="emit('run', row.item)"
      >
        <PhMagnifyingGlass v-if="row.item.icon" class="palette-search-icon" />
        <span class="palette-label">{{ row.item.label }}</span>
        <span v-if="row.item.hint" class="palette-hint">{{ row.item.hint }}</span>
        <UiMoney
          format="full"
          v-if="row.item.money"
          class="palette-money"
          :value="row.item.money.amount"
          :currency="row.item.money.currency"
          sign="always"
        />
        <kbd v-if="row.item.keys">{{ row.item.keys }}</kbd>
      </button>
    </template>
    <p v-if="tip" class="palette-list-tip">{{ tip }}</p>
  </div>
</template>

<style>
/* Unscoped: in the palette the list is portalled to body. */
.palette-list {
  overflow-y: auto;
  padding: var(--space-1) var(--space-2) var(--space-2);
}
.palette-list-tip {
  margin: var(--space-1) calc(-1 * var(--space-2)) calc(-1 * var(--space-2));
  padding: var(--space-2) var(--space-4);
  border-top: 1px solid var(--rule);
  color: var(--muted);
  font-size: var(--text-sm);
}
.palette-list-tip:first-child {
  margin-top: calc(-1 * var(--space-1));
  border-top: 0;
}
.palette-search-icon {
  flex: none;
  color: var(--muted);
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
