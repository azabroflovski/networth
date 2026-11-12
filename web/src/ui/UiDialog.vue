<script setup lang="ts">
import {
  DialogClose,
  DialogContent,
  DialogOverlay,
  DialogPortal,
  DialogRoot,
  DialogTitle,
} from "reka-ui";
import { t } from "@/i18n";
import UiButton from "./UiButton.vue";

defineProps<{ title: string }>();
const open = defineModel<boolean>("open", { default: false });
</script>

<template>
  <DialogRoot v-model:open="open">
    <DialogPortal>
      <DialogOverlay class="overlay" />
      <DialogContent class="dialog" :aria-describedby="undefined">
        <header class="dialog-head">
          <DialogTitle class="dialog-title">{{ title }}</DialogTitle>
          <DialogClose as-child>
            <UiButton variant="quiet" :aria-label="t('dialog.close')">✕</UiButton>
          </DialogClose>
        </header>
        <slot />
      </DialogContent>
    </DialogPortal>
  </DialogRoot>
</template>

<style>
/* Unscoped: content is portalled to body. */
.overlay {
  position: fixed;
  inset: 0;
  z-index: 20;
  background: rgb(0 0 0 / 0.25);
}
.dialog {
  position: fixed;
  top: 15vh;
  left: 50%;
  z-index: 21;
  width: min(480px, calc(100vw - 32px));
  translate: -50% 0;
  padding: var(--space-4) var(--space-5) var(--space-5);
  border: 1px solid var(--rule-strong);
  border-radius: var(--radius);
  background: var(--panel);
  color: var(--fg);
}
.dialog-head {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: var(--space-3);
}
.dialog-title {
  margin: 0;
  font-size: var(--text-lg);
  font-weight: 600;
}
</style>
