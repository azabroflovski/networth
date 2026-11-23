<script setup lang="ts">
import { createRecurring } from "@/workspace/recurring";
import type { NewRecurring } from "@/workspace/recurring";
import { t } from "@/lib/i18n";
import RecurringForm from "@/recurring/RecurringForm.vue";
import UiDialog from "@/ui/UiDialog.vue";

const open = defineModel<boolean>("open", { default: false });

async function save(values: NewRecurring) {
  await createRecurring(values);
  open.value = false;
}
</script>

<template>
  <UiDialog
    v-model:open="open"
    :title="t('recurring.new_title')"
    @open-auto-focus="(e: Event) => e.preventDefault()"
  >
    <RecurringForm :save="save" :cancel="t('edit.cancel')" @cancel="open = false" />
  </UiDialog>
</template>
