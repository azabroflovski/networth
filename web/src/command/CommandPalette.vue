<script setup lang="ts">
import { DialogContent, DialogOverlay, DialogPortal, DialogRoot, DialogTitle } from "reka-ui";
import { onMounted, onUnmounted } from "vue";
import { type RouteLocationNormalized, useRouter } from "vue-router";
import CommandList from "./CommandList.vue";
import { t } from "@/lib/i18n";
import { PAGES } from "@/app/pages";
import { inlineField, noteUse, palette } from "./palette";

// ⌘K: the command field in a window over any page. G then a letter goes to
// a page directly.
const router = useRouter();

// Where the app went, remembered under the same keys as the items: the
// sidebar counts as much as the palette.
function routeKey(route: RouteLocationNormalized): string | null {
  const id = route.params.id;
  if (typeof route.query.settings === "string") return `settings:${route.query.settings}`;
  if (route.name === "account") return `account:${id}`;
  if (route.name === "person") return `person:${id}`;
  if (route.name === "category") return `category:${id}`;
  return PAGES.some((p) => p.name === route.name) ? `page:${String(route.name)}` : null;
}
const note = (route: RouteLocationNormalized) => {
  const key = routeKey(route);
  if (key) noteUse(key);
};
// The page the app opened on counts too.
note(router.currentRoute.value);
const stopNoting = router.afterEach(note);
onUnmounted(stopNoting);

// ⌘K (Ctrl+K) from anywhere, fields too; G then a page's letter from outside
// a field, within a second.
let gAt = 0;
function onGlobalKey(event: KeyboardEvent) {
  if ((event.metaKey || event.ctrlKey) && event.code === "KeyK") {
    event.preventDefault();
    // The home page has the field in place: ⌘K goes to it.
    if (inlineField.value && !palette.open) inlineField.value.focus();
    else palette.open = !palette.open;
    return;
  }
  if (event.metaKey || event.ctrlKey || event.altKey || palette.open) return;
  const target = event.target as HTMLElement;
  if (target.closest("input, textarea, select, [contenteditable], [role=dialog]")) return;
  if (event.code === "KeyG") {
    gAt = Date.now();
    return;
  }
  // By the key's place, so a Russian layout works too.
  const page = PAGES.find((p) => `Key${p.key}` === event.code);
  if (page && Date.now() - gAt < 1000) {
    gAt = 0;
    event.preventDefault();
    event.stopImmediatePropagation();
    router.push({ name: page.name });
  }
}
onMounted(() => window.addEventListener("keydown", onGlobalKey, { capture: true }));
onUnmounted(() => window.removeEventListener("keydown", onGlobalKey, { capture: true }));
</script>

<template>
  <DialogRoot v-model:open="palette.open">
    <DialogPortal>
      <DialogOverlay class="ui-dialog-overlay" />
      <DialogContent class="palette" :aria-describedby="undefined">
        <DialogTitle class="palette-title">{{ t("palette.title") }}</DialogTitle>
        <CommandList @done="palette.open = false" />
      </DialogContent>
    </DialogPortal>
  </DialogRoot>
</template>

<style>
/* Unscoped: content is portalled to body. The overlay is the dialogs' own. */
.palette {
  position: fixed;
  top: 15vh;
  left: 50%;
  z-index: 21;
  display: flex;
  flex-direction: column;
  width: min(560px, calc(100vw - 32px));
  max-height: 60vh;
  translate: -50% 0;
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  box-shadow: var(--surface-shadow-lg);
  background: var(--raised);
  color: var(--fg);
  outline: none;
}
.palette-title {
  position: absolute;
  width: 1px;
  height: 1px;
  overflow: hidden;
  clip-path: inset(50%);
}
.palette .command {
  display: flex;
  flex-direction: column;
  min-height: 0;
}
</style>
