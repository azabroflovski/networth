<script setup lang="ts">
// icon: a square button holding an icon alone (×, a line's removal); its
// words go in v-tip and aria-label. outline: framed, a step back beside the
// main button, or one of a list of ways (providers). size: md, the height of
// fields; sm by a title, in a field or a row (its words smaller too).
withDefaults(
  defineProps<{
    variant?: "default" | "primary" | "danger" | "quiet" | "outline" | "link";
    size?: "sm" | "md";
    type?: "button" | "submit";
    icon?: boolean;
  }>(),
  { variant: "default", size: "md", type: "button" },
);
</script>

<template>
  <button
    :type="type"
    :class="['btn', variant, size, { icon, 'ui-action ui-quiet-line': variant === 'link' }]"
  >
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
.sm {
  height: var(--control-h-sm);
  padding: 0 var(--space-2);
  font-size: var(--text-sm);
}
/* A menu's or popover's trigger stays lit while it is open. */
.btn[data-state="open"] {
  background: var(--hover);
}
/* Armed by UiConfirm: the next press does what is not undone. */
.btn.armed {
  color: var(--danger);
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
.outline {
  border: var(--control-border);
}
.icon {
  justify-content: center;
  width: var(--control-h);
  padding: 0;
  color: var(--muted);
}
.icon.sm {
  width: var(--control-h-sm);
}
.icon:hover {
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
}
.link:disabled {
  opacity: 0.4;
}
</style>
