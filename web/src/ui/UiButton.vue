<script setup lang="ts">
withDefaults(
  defineProps<{
    variant?: "default" | "primary" | "danger" | "quiet";
    type?: "button" | "submit";
  }>(),
  { variant: "default", type: "button" },
);
</script>

<template>
  <button :type="type" :class="['btn', variant]">
    <slot />
  </button>
</template>

<style scoped>
.btn {
  display: inline-flex;
  align-items: center;
  gap: var(--space-2);
  height: var(--control-h);
  padding: 0 var(--space-3);
  border: 1px solid var(--rule-strong);
  border-radius: var(--radius);
  background: var(--panel);
  cursor: pointer;
  white-space: nowrap;
}
.btn:hover {
  background: var(--surface);
}
.btn:disabled {
  opacity: 0.5;
  cursor: default;
}
.btn :slotted(kbd) {
  border-color: currentColor;
  background: none;
  color: inherit;
  opacity: 0.7;
}
.primary {
  background: var(--accent);
  border-color: var(--accent);
  color: var(--accent-fg);
}
.primary:hover {
  background: var(--accent);
  filter: brightness(1.1);
}
.danger {
  color: var(--danger);
}
.quiet {
  border-color: transparent;
  background: none;
  color: var(--muted);
}
.quiet:hover {
  color: var(--fg);
  background: var(--surface);
}
</style>
