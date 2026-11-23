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
import UiButton from "./UiButton.vue";

// over: a dialog that can open on top of another one (a confirmation);
// wide: room for a row of choices.
defineProps<{ title: string; over?: boolean; wide?: boolean }>();
const open = defineModel<boolean>("open", { default: false });
// Lets a dialog choose its first focus instead of the first button (×).
const emit = defineEmits<{ openAutoFocus: [event: Event] }>();
</script>

<template>
  <DialogRoot v-model:open="open">
    <DialogPortal>
      <DialogOverlay class="ui-dialog-overlay" :class="{ over }" />
      <DialogContent
        class="ui-dialog"
        :class="{ over, wide }"
        :aria-describedby="undefined"
        @open-auto-focus="(event: Event) => emit('openAutoFocus', event)"
      >
        <header class="ui-dialog-head">
          <DialogTitle class="ui-dialog-title">{{ title }}</DialogTitle>
          <DialogClose as-child>
            <UiButton variant="quiet" v-tip="t('dialog.close')"><PhX /></UiButton>
          </DialogClose>
        </header>
        <slot />
      </DialogContent>
    </DialogPortal>
  </DialogRoot>
</template>

<style>
/* Unscoped: content is portalled to body. */
.ui-dialog-overlay {
  position: fixed;
  inset: 0;
  z-index: 20;
  background: rgb(0 0 0 / 0.28);
  backdrop-filter: blur(3px);
}
.ui-dialog {
  position: fixed;
  top: 15vh;
  left: 50%;
  z-index: 21;
  width: min(480px, calc(100vw - 32px));
  translate: -50% 0;
  padding: var(--space-4) var(--space-5) var(--space-5);
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  /* Held above the page by depth, not a dark outline. */
  box-shadow: var(--surface-shadow-lg);
}
.ui-dialog.wide {
  width: min(600px, calc(100vw - 32px));
}
.ui-dialog-head {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: var(--space-3);
}
/* Above other dialogs (20–21) and their popups (30). */
.ui-dialog-overlay.over {
  z-index: 40;
}
.ui-dialog.over {
  z-index: 41;
}
.ui-dialog-title {
  margin: 0;
  font-size: var(--text-lg);
  font-weight: 600;
}
</style>
