<script setup lang="ts">
import { PhCaretRight } from "@phosphor-icons/vue";
import { RouterLink, type RouteLocationRaw } from "vue-router";

// A section of a page: its title (with `to`, a link to the section's own
// page, a caret after it), what it holds, and under it (slot `note`) what
// it comes to, said as a quiet sentence.
defineProps<{ title: string; to?: RouteLocationRaw }>();
</script>

<template>
  <section class="ui-section">
    <h2 class="head">
      <RouterLink v-if="to" :to="to" class="link"
        >{{ title }}<PhCaretRight class="caret"
      /></RouterLink>
      <template v-else>{{ title }}</template>
    </h2>
    <slot />
    <p v-if="$slots.note" class="note"><slot name="note" /></p>
  </section>
</template>

<style scoped>
.ui-section {
  margin-top: var(--space-5);
}
.head {
  margin: 0 0 var(--space-3);
  font-size: var(--text-lg);
  font-weight: 600;
  letter-spacing: var(--tracking-tight);
}
.link {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  color: inherit;
  text-decoration: none;
}
.caret {
  width: 18px;
  height: 18px;
  color: var(--muted);
}
.link:hover .caret {
  color: var(--fg);
}
/* Under the content; alone, right under the title. */
.note {
  margin: var(--space-3) 0 0;
  color: var(--secondary);
}
.head + .note {
  margin-top: 0;
}
</style>
