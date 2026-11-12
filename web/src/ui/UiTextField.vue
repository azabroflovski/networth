<script setup lang="ts">
defineProps<{ invalid?: boolean }>();
const model = defineModel<string>({ default: "" });
</script>

<template>
  <input v-model="model" class="field" :aria-invalid="invalid || undefined" />
</template>

<style scoped>
.field {
  width: 100%;
  min-width: 0;
  height: var(--control-h);
  padding: 0 var(--space-2);
  border: 1px solid var(--rule);
  border-radius: var(--radius);
  background: var(--panel);
}
.field:hover {
  border-color: var(--rule-strong);
}
.field:focus {
  border-color: var(--accent);
  outline: none;
}
.field[aria-invalid] {
  border-color: var(--danger);
}
.field::placeholder {
  color: var(--muted);
}
</style>
