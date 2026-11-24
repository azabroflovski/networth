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
    :class="[
      'ui-btn',
      `ui-btn-${variant}`,
      `ui-btn-${size}`,
      { 'ui-btn-icon': icon, 'ui-action ui-quiet-line': variant === 'link' },
    ]"
  >
    <slot />
  </button>
</template>

<style scoped>
/* Prefixed classes: a page's own .quiet or .link cannot reach the button
   (a page's scoped rules land on a child component's root too). */
.ui-btn {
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
.ui-btn:hover {
  background: var(--hover);
}
.ui-btn-sm {
  height: var(--control-h-sm);
  padding: 0 var(--space-2);
  font-size: var(--text-sm);
}
/* A menu's or popover's trigger stays lit while it is open. */
.ui-btn[data-state="open"] {
  background: var(--hover);
}
/* Armed by UiConfirm: the next press does what is not undone. */
.ui-btn.armed {
  color: var(--danger);
}
.ui-btn:disabled {
  opacity: 0.4;
  cursor: default;
  background: none;
}
.ui-btn-primary:disabled {
  background: var(--accent);
  filter: none;
}
.ui-btn :slotted(kbd) {
  border: 0;
  background: none;
  color: inherit;
  opacity: 0.6;
  padding: 0;
}
.ui-btn-primary {
  background: var(--accent);
  color: var(--accent-fg);
  font-weight: 500;
}
.ui-btn-primary:hover {
  background: var(--accent);
  filter: brightness(1.08);
}
.ui-btn-danger {
  color: var(--danger);
}
.ui-btn-quiet {
  color: var(--muted);
}
.ui-btn-quiet:hover {
  color: var(--fg);
}
.ui-btn-outline {
  border: var(--control-border);
}
.ui-btn-icon {
  justify-content: center;
  width: var(--control-h);
  padding: 0;
  color: var(--muted);
}
.ui-btn-icon.ui-btn-sm {
  width: var(--control-h-sm);
}
.ui-btn-icon:hover {
  color: var(--fg);
}
/* An action inside text: no frame, underlined on hover. */
.ui-btn-link {
  height: auto;
  padding: 0;
  font: inherit;
}
.ui-btn-link:hover {
  background: none;
}
.ui-btn-link:disabled {
  opacity: 0.4;
}
</style>
