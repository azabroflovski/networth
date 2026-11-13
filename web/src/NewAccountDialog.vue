<script lang="ts">
import { reactive } from "vue";

// Opened from anywhere an account is missing; the sidebar renders it.
export const newAccountDialog = reactive({ open: false });
</script>

<script setup lang="ts">
import type { Account } from "@/api/types";
import { t } from "@/i18n";
import NewAccountForm from "@/NewAccountForm.vue";
import UiDialog from "@/ui/UiDialog.vue";

const open = defineModel<boolean>("open", { default: false });
const emit = defineEmits<{ created: [account: Account] }>();

function created(account: Account) {
  open.value = false;
  emit("created", account);
}
</script>

<template>
  <!-- The form puts the cursor in the name itself, not on the close button. -->
  <UiDialog
    v-model:open="open"
    :title="t('account.new_title')"
    wide
    @open-auto-focus="(e: Event) => e.preventDefault()"
  >
    <NewAccountForm :cancel="t('edit.cancel')" @created="created" @cancel="open = false" />
  </UiDialog>
</template>
