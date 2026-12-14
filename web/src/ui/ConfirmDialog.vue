<script setup lang="ts">
import { computed, ref } from "vue";
import { answer, question } from "./confirm";
import { t } from "@/lib/i18n";
import UiButton from "./UiButton.vue";
import UiDialog from "./UiDialog.vue";

// Closing the dialog (Esc, ×, a click outside) is a "no".
const open = computed({
  get: () => question.current !== null,
  set: (value: boolean) => {
    if (!value) answer(false);
  },
});

// The safe answer takes the focus for a destructive question, the confirmation otherwise.
const cancelButton = ref<{ $el: HTMLElement }>();
const confirmButton = ref<{ $el: HTMLElement }>();
function focusFirst(event: Event) {
  event.preventDefault();
  (question.current?.danger ? cancelButton : confirmButton).value?.$el.focus();
}
</script>

<template>
  <UiDialog
    v-model:open="open"
    over
    :title="question.current?.title ?? ''"
    @open-auto-focus="focusFirst"
  >
    <p v-if="question.current?.text" class="text">{{ question.current.text }}</p>
    <div class="actions ui-dialog-actions">
      <UiButton ref="cancelButton" @click="answer(false)">{{
        question.current?.cancel ?? t("confirm.cancel")
      }}</UiButton>
      <UiButton
        ref="confirmButton"
        :variant="question.current?.danger ? 'danger' : 'primary'"
        @click="answer(true)"
      >
        {{ question.current?.confirm }}
      </UiButton>
    </div>
  </UiDialog>
</template>

<style scoped>
.text {
  margin: 0 0 var(--space-4);
  color: var(--muted);
}
.actions {
  display: flex;
  justify-content: flex-end;
  gap: var(--space-2);
}
</style>
