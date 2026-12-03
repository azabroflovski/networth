<script setup lang="ts">
import type { Component } from "vue";
import { RouterLink, type RouteLocationRaw } from "vue-router";

// An item of UiList in two parts. Left: the title, then (slot `inline`) what
// goes right after it, a dot apart ("Интернет · 150 000"); under it a quiet
// line (`meta`, or its slot; a field there shows whole). Right: the
// default slot (a figure) and `aside` under it, or `action`, what to do with
// it ("Оплатить"), at the text's size. An icon in a soft circle before it,
// if given. A link with `to`; a button with `button` (its click); else still.
// `quiet`: what matters less (archived, settled); `fresh`: just written,
// marked for a moment. `danger`: what cannot be undone, its title red.
defineProps<{
  to?: RouteLocationRaw;
  button?: boolean;
  icon?: Component;
  title: string;
  meta?: string;
  quiet?: boolean;
  fresh?: boolean;
  danger?: boolean;
}>();
defineEmits<{ click: [] }>();
</script>

<template>
  <li class="ui-list-item" :class="{ quiet, fresh, danger }">
    <component
      :is="to ? RouterLink : button ? 'button' : 'div'"
      :to="to"
      :type="button ? 'button' : undefined"
      class="body"
      :class="{ lit: to || button }"
      @click="$emit('click')"
    >
      <span v-if="icon" class="mark"><component :is="icon" /></span>
      <span class="what">
        <span class="title"
          >{{ title
          }}<template v-if="$slots.inline"
            ><span class="dot" aria-hidden="true"> · </span
            ><span class="inline"><slot name="inline" /></span></template
        ></span>
        <span v-if="meta || $slots.meta" class="meta"><slot name="meta">{{ meta }}</slot></span>
      </span>
      <span v-if="$slots.default || $slots.aside" class="how">
        <span class="value"><slot /></span>
        <span v-if="$slots.aside" class="meta"><slot name="aside" /></span>
      </span>
      <span v-if="$slots.action" class="action"><slot name="action" /></span>
    </component>
  </li>
</template>

<style scoped>
.ui-list-item {
  position: relative;
  font-size: var(--text-lg);
}
/* Items apart by a faint line, a step darker than the card, inset like the
   text. */
.ui-list-item + .ui-list-item::before {
  content: "";
  position: absolute;
  top: 0;
  right: var(--row-pad-x);
  left: var(--row-pad-x);
  height: 1px;
  background: var(--rule-soft);
}
.body {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  width: calc(100% + 2 * var(--row-out, var(--row-pad-x)));
  margin-inline: calc(-1 * var(--row-out, var(--row-pad-x)));
  padding: var(--space-2) var(--row-pad-x);
  border: 0;
  border-radius: var(--row-radius, var(--radius-lg));
  background: none;
  color: inherit;
  font: inherit;
  text-align: left;
  text-decoration: none;
}
.body.lit {
  cursor: pointer;
}
.body.lit:hover {
  background: var(--row-hover, var(--hover-soft));
}
.fresh .body {
  background: var(--fresh);
}
.mark {
  display: grid;
  flex: none;
  place-items: center;
  width: 44px;
  height: 44px;
  border-radius: 50%;
  /* White on a card; on a page without one, the card's grey. */
  background: var(--mark-ground, var(--bg));
  color: var(--secondary);
}
.mark :deep(svg) {
  width: 22px;
  height: 22px;
}
.what {
  display: flex;
  flex: 1;
  flex-direction: column;
  min-width: 0;
}
.title,
.meta {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.dot {
  color: var(--muted);
}
.inline {
  color: var(--secondary);
}
.meta {
  color: var(--muted);
  font-size: var(--text);
}
/* A field in the quiet line (a limit set in place): its ring shows whole. */
.meta:has(input) {
  overflow: visible;
}
.action {
  flex: none;
  font-size: var(--text);
  font-weight: 500;
}
.how {
  display: flex;
  flex: none;
  flex-direction: column;
  align-items: flex-end;
  max-width: 50%;
  text-align: right;
}
.value {
  display: flex;
  flex-direction: column;
  align-items: flex-end;
}
.quiet .title,
.quiet .value {
  color: var(--muted);
}
.danger .title,
.danger .mark {
  color: var(--danger);
}
</style>
