<template>
  <!-- Fields that belong together (what it is; how much and from where;
       when): close to each other, apart from the next group (UiForm). -->
  <div class="ui-field-group"><slot /></div>
</template>

<style scoped>
.ui-field-group {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  gap: var(--space-3);
  min-width: 0;
}
</style>
