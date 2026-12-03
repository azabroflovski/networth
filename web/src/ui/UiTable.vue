<script setup lang="ts" generic="Row">
import UiCard from "./UiCard.vue";
import UiContextMenu from "./UiContextMenu.vue";

// A table on a card, in the language of the lists: quiet titles over the
// columns (no line, air under them), rows parted by faint lines, no frames.
// Columns are given once: `main` is the row's name, in the text's colour
// (the same size as the rest: columns are peers; larger once folded into a
// list item); `accent` the figure the row is about, at the end; the rest a
// step quieter. A cell is the slot `cell-<key>` (the row in it); a column without
// a label shows no title. Narrow, a row folds as a list item: the main
// column and the accent on top, the rest in one quiet line under them, a dot
// apart. `menu`: what a right click (a long press) on a row offers; `quiet`:
// rows that matter less (paused, archived); `plain`: no card, the page's
// whole content.
export type Column = {
  key: string;
  label?: string;
  // A grid track: "minmax(0, 1fr)" unless said.
  width?: string;
  end?: boolean;
  main?: boolean;
  accent?: boolean;
};

const props = defineProps<{
  columns: Column[];
  rows: Row[];
  rowKey: (row: Row) => string;
  menu?: (row: Row) => InstanceType<typeof UiContextMenu>["$props"]["items"];
  quiet?: (row: Row) => boolean;
  plain?: boolean;
}>();

const tracks = () => props.columns.map((c) => c.width ?? "minmax(0, 1fr)").join(" ");
const role = (c: Column) => (c.main ? "main" : c.accent ? "accent" : "rest");
</script>

<template>
  <UiCard class="ui-table" :plain="plain" rows :style="{ '--tracks': tracks() }">
    <div class="head">
      <span v-for="c in columns" :key="c.key" :class="[role(c), { end: c.end }]">{{
        c.label ?? ""
      }}</span>
    </div>
    <template v-for="row in rows" :key="rowKey(row)">
      <UiContextMenu v-if="menu" :items="menu(row)">
        <div class="row" :class="{ quiet: quiet?.(row) }">
          <span
            v-for="c in columns"
            :key="c.key"
            class="cell"
            :class="[role(c), c.key, { end: c.end }]"
            ><slot :name="`cell-${c.key}`" :row="row"
          /></span>
        </div>
      </UiContextMenu>
      <div v-else class="row" :class="{ quiet: quiet?.(row) }">
        <span
          v-for="c in columns"
          :key="c.key"
          class="cell"
          :class="[role(c), c.key, { end: c.end }]"
          ><slot :name="`cell-${c.key}`" :row="row"
        /></span>
      </div>
    </template>
  </UiCard>
</template>

<style scoped>
.ui-table {
  container-type: inline-size;
}
.head,
.row {
  display: grid;
  grid-template-columns: var(--tracks);
  gap: 0 var(--space-4);
  align-items: baseline;
  margin-inline: calc(-1 * var(--row-out, var(--row-pad-x)));
  padding-inline: var(--row-pad-x);
}
.head {
  padding-block: var(--space-2);
  color: var(--muted);
  font-size: var(--text-meta);
}
.row {
  position: relative;
  min-height: 52px;
  align-content: center;
  padding-block: var(--space-2);
  border-radius: var(--row-radius, var(--radius-lg));
  color: var(--secondary);
}
.row:hover,
.row[data-state="open"] {
  background: var(--row-hover, var(--hover-soft));
}
/* Rows apart by a faint line, as in the lists; none under the titles. */
.row ~ .row::before {
  content: "";
  position: absolute;
  top: 0;
  right: var(--row-pad-x);
  left: var(--row-pad-x);
  height: 1px;
  background: var(--rule-soft);
}
.cell {
  min-width: 0;
}
.row > .main {
  color: var(--fg);
}
.row > .accent {
  color: var(--fg);
  font-variant-numeric: tabular-nums;
}
.end {
  text-align: right;
}
.quiet > .cell {
  opacity: 0.5;
}
/* Narrow: a row folds as a list item. */
@container (max-width: 720px) {
  .head {
    display: none;
  }
  .row {
    display: flex;
    flex-wrap: wrap;
    align-items: baseline;
    gap: 0;
  }
  .main {
    margin-right: var(--space-3);
    font-size: var(--text-lg);
  }
  .main {
    flex: 1;
    order: 0;
  }
  .accent {
    order: 1;
    text-align: right;
  }
  .row::after {
    content: "";
    flex-basis: 100%;
    order: 2;
  }
  .rest {
    order: 3;
    color: var(--muted);
    font-size: var(--text);
  }
  .rest ~ .rest::before {
    content: "·";
    margin-inline: 0.4em;
  }
}
</style>
