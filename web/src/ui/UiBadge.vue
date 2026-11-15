<script setup lang="ts">
// A small mark of a state or a property, not pressed. Quiet by default, for
// what qualifies the text beside it ("debt", a count waiting); strong for what
// singles out one item among its neighbours ("this device", "recommended").
// Tags (#name) are the user's data and chips are controls; neither is this.
defineProps<{ variant?: "quiet" | "strong" }>();
</script>

<template>
  <span class="badge" :class="variant ?? 'quiet'"><slot /></span>
</template>

<style scoped>
.badge {
  display: inline-flex;
  flex: none;
  align-items: center;
  border-radius: 999px;
  white-space: nowrap;
}
.quiet {
  padding: 0 6px;
  background: var(--hover);
  color: var(--muted);
  font-size: var(--text-xs);
  line-height: 18px;
}
.strong {
  padding: 1px var(--space-2);
  background: var(--hover-strong);
  color: var(--fg);
  font-size: var(--text-sm);
  font-weight: 500;
}
</style>
