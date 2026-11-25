<script setup lang="ts">
import { CollapsibleContent, CollapsibleRoot, CollapsibleTrigger } from "reka-ui";

// What is kept out of the way under a quiet line that shows it (the archived
// accounts, the people settled with): the line is `label`, the rest the
// slot, shown on a click.
defineProps<{ label: string }>();
const open = defineModel<boolean>("open", { default: false });
</script>

<template>
  <CollapsibleRoot v-model:open="open" class="ui-collapsible">
    <CollapsibleTrigger class="trigger">{{ label }}</CollapsibleTrigger>
    <CollapsibleContent><slot /></CollapsibleContent>
  </CollapsibleRoot>
</template>

<style scoped>
.ui-collapsible {
  margin-top: var(--space-5);
}
.trigger {
  margin-bottom: var(--space-2);
  padding: 0;
  border: 0;
  background: none;
  color: var(--muted);
  font: inherit;
  cursor: pointer;
}
.trigger:hover,
.trigger[data-state="open"] {
  color: var(--fg);
}
</style>
