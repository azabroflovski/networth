<script lang="ts">
import { reactive } from "vue";

// Opened from anywhere an account is missing; the sidebar renders it.
export const newAccountDialog = reactive({ open: false });
</script>

<script setup lang="ts">
import type { AccountValues } from "./kinds";
import AccountForm from "./AccountForm.vue";
import type { Account } from "@/lib/api/types";
import { createAccount } from "@/workspace/accounts";
import { t } from "@/lib/i18n";
import UiDialog from "@/ui/UiDialog.vue";

const open = defineModel<boolean>("open", { default: false });
const emit = defineEmits<{ created: [account: Account] }>();

async function save(values: AccountValues) {
  const account = await createAccount(values);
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
    <AccountForm :save="save" :cancel="t('edit.cancel')" @cancel="open = false" />
  </UiDialog>
</template>
