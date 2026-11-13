<script setup lang="ts">
withDefaults(
  defineProps<{
    variant?: "default" | "primary" | "danger" | "quiet" | "link";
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
  border: 0;
  border-radius: var(--radius);
  background: none;
  cursor: pointer;
  white-space: nowrap;
}
.btn:hover {
  background: var(--hover);
}
.btn:disabled {
  opacity: 0.4;
  cursor: default;
  background: none;
}
.primary:disabled {
  background: var(--accent);
  filter: none;
}
.btn :slotted(kbd) {
  border: 0;
  background: none;
  color: inherit;
  opacity: 0.6;
  padding: 0;
}
.primary {
  background: var(--accent);
  color: var(--accent-fg);
  font-weight: 500;
}
.primary:hover {
  background: var(--accent);
  filter: brightness(1.08);
}
.danger {
  color: var(--danger);
}
.quiet {
  color: var(--muted);
}
.quiet:hover {
  color: var(--fg);
}
/* An action inside text: no frame, underlined on hover. */
.link {
  height: auto;
  padding: 0;
  font: inherit;
}
.link:hover {
  background: none;
  text-decoration: underline;
}
.link:disabled {
  opacity: 0.4;
  text-decoration: none;
}
</style>
