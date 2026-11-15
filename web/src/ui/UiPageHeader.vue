<template>
  <header class="page-head">
    <div class="titles">
      <h1><slot /></h1>
      <p v-if="$slots.subtitle" class="subtitle"><slot name="subtitle" /></p>
    </div>
    <div class="actions"><slot name="actions" /></div>
  </header>
</template>

<style scoped>
.page-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: var(--space-4);
  margin-bottom: var(--space-5);
}
.titles {
  flex: 1;
  min-width: 0;
}
h1 {
  margin: 0;
  font-size: var(--text-xl);
  font-weight: 600;
  line-height: 1.3;
}
.subtitle {
  margin: var(--space-1) 0 0;
  color: var(--muted);
}
.actions {
  display: flex;
  align-items: center;
  gap: var(--space-1);
}
</style>
