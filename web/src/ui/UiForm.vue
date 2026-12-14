<script setup lang="ts">
// A form entering something: its groups (UiFieldGroup) told apart by air
// rather than headings, the buttons last, on the right. Checked by the app,
// not the browser (`novalidate`): the errors show by the fields.
const emit = defineEmits<{ submit: [] }>();
</script>

<template>
  <form class="ui-form" novalidate @submit.prevent="emit('submit')">
    <slot />
    <div v-if="$slots.actions" class="ui-form-actions"><slot name="actions" /></div>
  </form>
</template>

<style scoped>
/* A form's fields are large and soft, as the dialogs that hold them; the
   page's tools and values edited in place keep the usual size. */
.ui-form {
  --control-h: 48px;
  --radius: 12px;
  --field-pad-x: var(--space-4);
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  gap: var(--space-5);
  min-width: 0;
}
.ui-form-actions {
  display: flex;
  justify-content: flex-end;
  gap: var(--space-2);
}
</style>
