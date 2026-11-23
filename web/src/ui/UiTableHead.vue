<template>
  <!-- The column titles of a table: quiet, over a line kept off the edges.
       Columns come from --cols set on the table by the page. -->
  <div class="ui-table-head"><slot /></div>
</template>

<style scoped>
.ui-table-head {
  position: relative;
  display: grid;
  grid-template-columns: var(--cols);
  gap: 0 var(--space-3);
  align-items: baseline;
  margin-inline: calc(-1 * var(--row-pad-x));
  padding: 0 var(--row-pad-x) var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
}
.ui-table-head::after {
  content: "";
  position: absolute;
  right: var(--row-pad-x);
  bottom: 0;
  left: var(--row-pad-x);
  height: 1px;
  background: var(--rule);
  pointer-events: none;
}
</style>
