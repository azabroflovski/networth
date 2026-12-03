<script setup lang="ts">
// A row of a table, in the --cols the page sets on the table: no lines, the
// one under the pointer lit as a soft rounded band (`still`: none, the rows
// are read, not picked; lit only while a menu opened on it is open). Its cells sit on one line, the first; a second line
// in one of them goes under it and moves nothing else. The cell marked
// `ui-row-actions` (an element holding the ⋯, not the menu itself) is always
// there, faintly, so its column reads as one; clear on the row under the
// pointer, and on a touch screen. A value changed in place shows under the
// pointer on a fill a step darker than the lit row.
defineProps<{ still?: boolean }>();
</script>

<template>
  <div class="ui-table-row" :class="{ still }"><slot /></div>
</template>

<style scoped>
.ui-table-row {
  position: relative;
  display: grid;
  grid-template-columns: var(--cols);
  gap: 0 var(--space-3);
  align-items: baseline;
  align-content: center;
  min-height: var(--row-h);
  margin-inline: calc(-1 * var(--row-out, var(--row-pad-x)));
  padding: 0 var(--row-pad-x);
  border-radius: var(--row-radius, var(--radius-lg));
  --inline-hover: var(--hover);
}
.ui-table-row:not(.still):hover,
.ui-table-row[data-state="open"] {
  background: var(--row-hover, var(--hover-soft));
}
:slotted(.ui-row-actions) {
  align-self: center;
  justify-self: end;
  opacity: 0.3;
}
.ui-table-row:hover :slotted(.ui-row-actions),
:slotted(.ui-row-actions:focus-within),
:slotted(.ui-row-actions:focus-visible),
:slotted(.ui-row-actions[data-state="open"]),
:slotted(.ui-row-actions:has([data-state="open"])) {
  opacity: 1;
}
@media (hover: none) {
  :slotted(.ui-row-actions) {
    opacity: 1;
  }
}
</style>
