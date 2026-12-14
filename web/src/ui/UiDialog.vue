<script setup lang="ts">
import { PhX } from "@phosphor-icons/vue";
import {
  DialogClose,
  DialogContent,
  DialogOverlay,
  DialogPortal,
  DialogRoot,
  DialogTitle,
} from "reka-ui";
import { t } from "@/lib/i18n";

// over: a dialog that can open on top of another one (a confirmation);
// wide: room for a row of choices; narrow: a short form (an account).
// hideTitle: the content says what it is (an operation's view); the title
// stays for screen readers.
defineProps<{
  title: string;
  over?: boolean;
  wide?: boolean;
  narrow?: boolean;
  hideTitle?: boolean;
}>();
const open = defineModel<boolean>("open", { default: false });
// Lets a dialog choose its first focus; left alone, the dialog itself takes
// it, not its first button (the ×, which would show its ring at once).
const emit = defineEmits<{ openAutoFocus: [event: Event] }>();
function onOpenFocus(event: Event) {
  emit("openAutoFocus", event);
  if (event.defaultPrevented) return;
  event.preventDefault();
  (event.target as HTMLElement | null)?.focus();
}
</script>

<template>
  <DialogRoot v-model:open="open">
    <DialogPortal>
      <DialogOverlay class="ui-dialog-overlay" :class="{ over }" />
      <DialogContent
        class="ui-dialog"
        :class="{ over, wide, narrow }"
        :aria-describedby="undefined"
        @open-auto-focus="onOpenFocus"
      >
        <header class="ui-dialog-head">
          <DialogTitle class="ui-dialog-title" :class="{ hidden: hideTitle }">{{
            title
          }}</DialogTitle>
          <DialogClose class="ui-dialog-close" :aria-label="t('dialog.close')">
            <PhX weight="bold" />
          </DialogClose>
        </header>
        <slot />
      </DialogContent>
    </DialogPortal>
  </DialogRoot>
</template>

<style>
/* Unscoped: content is portalled to body. A calm sheet over a dimmed page:
   room around the form, the title as large as a page's, no blur. */
.ui-dialog-overlay {
  position: fixed;
  inset: 0;
  z-index: 20;
  background: var(--scrim);
}
.ui-dialog {
  position: fixed;
  top: 50%;
  left: 50%;
  z-index: 21;
  width: min(520px, calc(100vw - 32px));
  /* In the middle, as tall as the screen allows less a margin. */
  max-height: calc(100vh - 48px);
  overflow-y: auto;
  translate: -50% -50%;
  /* Its own scale, measured off Yandex ID's dialogs: text 16, quiet lines
     14, a block's title 20, the dialog's title and a form's amount 32, an
     amount shown 48. */
  --text: 1rem;
  --text-meta: 0.875rem;
  --text-sm: 0.8125rem;
  --text-lg: 1.25rem;
  --text-xl: 2rem;
  --text-figure: 3rem;
  /* One margin all round: sides no heavier than the top. */
  padding: 32px;
  font-size: var(--text);
  border-radius: 32px;
  background: var(--raised);
  color: var(--fg);
  /* Held above the page by depth, not a dark outline. */
  box-shadow: var(--surface-shadow-lg);
}
/* Focused itself as it opens: no ring around the whole window. */
.ui-dialog:focus,
.ui-dialog:focus-visible {
  outline: none;
}
.ui-dialog.wide {
  width: min(640px, calc(100vw - 32px));
}
.ui-dialog.narrow {
  width: min(432px, calc(100vw - 32px));
}
.ui-dialog-head {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: var(--space-3);
  margin-bottom: var(--space-5);
}
/* The close cross on the title's line: large and bold, grey, black under
   the pointer, no ground of its own. */
.ui-dialog-close {
  display: grid;
  flex: none;
  place-items: center;
  width: 32px;
  height: 32px;
  margin: 2px -4px 0 0;
  padding: 0;
  border: 0;
  background: none;
  color: var(--muted);
  cursor: pointer;
}
.ui-dialog-close:hover {
  color: var(--fg);
}
.ui-dialog-close svg {
  width: 24px;
  height: 24px;
}
/* A dialog's buttons across its width, the main one first and large; the
   way out is the ✕ (a form here has no "Cancel"), a confirmation keeps its
   second answer under the main one. */
.ui-dialog .ui-form-actions,
.ui-dialog-actions {
  flex-direction: column-reverse;
  align-items: stretch;
  gap: var(--space-2);
  margin-top: var(--space-2);
}
.ui-dialog .ui-form-actions .ui-btn,
.ui-dialog .ui-dialog-actions .ui-btn {
  justify-content: center;
  width: 100%;
  height: 52px;
  border-radius: var(--radius-lg);
  font-size: var(--text);
  font-weight: 500;
}
/* A list's rows in a dialog read at its text's size. */
.ui-dialog .ui-list .ui-list-item {
  font-size: var(--text);
}
/* Above other dialogs (20–21) and their popups (30). */
.ui-dialog-overlay.over {
  z-index: 40;
}
.ui-dialog.over {
  z-index: 41;
}
.ui-dialog-title.hidden {
  position: absolute;
  width: 1px;
  height: 1px;
  overflow: hidden;
  clip-path: inset(50%);
}
/* Without a title the cross takes no line of its own: it sits in the
   corner, level with the content's top. */
.ui-dialog-head:has(.ui-dialog-title.hidden) {
  position: absolute;
  top: 32px;
  right: 32px;
  margin: 0;
}
.ui-dialog-title {
  margin: 0;
  font-size: var(--text-xl);
  font-weight: 600;
  letter-spacing: var(--tracking-tight);
  line-height: 1.2;
}
/* Narrow: a sheet from the bottom, the whole width. */
@media (max-width: 599px) {
  .ui-dialog-head:has(.ui-dialog-title.hidden) {
    top: var(--space-4);
    right: var(--space-4);
  }
  .ui-dialog,
  .ui-dialog.wide,
  .ui-dialog.narrow {
    top: auto;
    bottom: 0;
    translate: -50% 0;
    width: 100%;
    max-height: 90vh;
    padding: var(--space-4) var(--space-4) var(--space-5);
    border-radius: 32px 32px 0 0;
  }
}
</style>
