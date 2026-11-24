<script setup lang="ts">
import { PhInfo, PhWarningCircle } from "@phosphor-icons/vue";
import type { Component } from "vue";
import type { RouteLocationRaw } from "vue-router";
import UiLink from "./UiLink.vue";

// What needs doing, said once on a page: one sentence and one way to do it
// (`action`, a page or a click), right after it. Only when there is
// something to do; it goes away when it is done, so it cannot be closed.
// A light ground and a quiet icon, no frame: a sentence of the page set a
// little apart. "problem", tinted red, for something that failed. `icon`
// says what it is about when "i" says too little (a clock for payments).
// `plain`: no ground, a line of the page's own text with its icon, for what
// sits among other lines (payments due by the home page's field).
withDefaults(
  defineProps<{
    tone?: "attention" | "problem";
    plain?: boolean;
    icon?: Component;
    action?: string;
    to?: RouteLocationRaw;
  }>(),
  { tone: "attention" },
);
const emit = defineEmits<{ act: [] }>();
</script>

<template>
  <p class="ui-callout" :class="[tone, { plain }]" :role="tone === 'problem' ? 'alert' : 'status'">
    <PhWarningCircle v-if="tone === 'problem'" class="icon" weight="fill" />
    <component :is="icon" v-else-if="icon" class="icon" />
    <PhInfo v-else class="icon" />
    <span
      ><slot /><template v-if="action"
        >&ensp;<UiLink :to="to" arrow class="action" @click="emit('act')">{{
          action
        }}</UiLink></template
      ></span
    >
  </p>
</template>

<style scoped>
.ui-callout {
  display: flex;
  align-items: flex-start;
  gap: var(--space-2);
  margin: 0;
  padding: var(--space-3) var(--space-4);
  border-radius: var(--radius-lg);
  background: var(--hover);
  line-height: 1.5;
}
.ui-callout.plain {
  padding: 0;
  background: none;
}
.ui-callout.problem {
  background: color-mix(in oklch, var(--danger) 8%, transparent);
}
/* On the first line, whatever the wrapping. */
.icon {
  flex: none;
  margin-top: 0.2em;
  color: var(--muted);
}
.problem .icon {
  color: var(--danger);
}
.action {
  white-space: nowrap;
}
</style>
