<script setup lang="ts">
import type { Recurring } from "@/lib/api/types";
import { createRecurring, type NewRecurring, updateRecurring } from "@/workspace/recurring";
import { t } from "@/lib/i18n";
import RecurringForm from "@/recurring/RecurringForm.vue";
import UiDialog from "@/ui/UiDialog.vue";

// A new recurring payment, or one changed whole (`recurring`): the same form.
const props = defineProps<{ recurring?: Recurring | null }>();
const open = defineModel<boolean>("open", { default: false });

async function save(values: NewRecurring) {
  if (props.recurring) await updateRecurring(props.recurring, values);
  else await createRecurring(values);
  open.value = false;
}
</script>

<template>
  <UiDialog
    v-model:open="open"
    :title="recurring ? t('recurring.edit_title') : t('recurring.new_title')"
    @open-auto-focus="(e: Event) => e.preventDefault()"
  >
    <RecurringForm
      :key="recurring?.id"
      :recurring="recurring"
      :save="save"
      :cancel="t('edit.cancel')"
      @cancel="open = false"
    />
  </UiDialog>
</template>
