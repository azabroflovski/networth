<script setup lang="ts">
import { t } from "@/lib/i18n";
import { accountOptions } from "@/transactions/options";
import UiInlineCombobox from "@/ui/UiInlineCombobox.vue";

// An own account money leaves or comes into; marked while there is none.
defineProps<{
  accountId: string | null;
  missing?: boolean;
  placeholder?: string;
  disabled?: boolean;
}>();
const emit = defineEmits<{ change: [accountId: string] }>();
</script>

<template>
  <span class="part" :class="{ missing, fixed: disabled }">
    <UiInlineCombobox
      bare
      :disabled="disabled"
      :value="accountId"
      :options="accountOptions"
      :placeholder="placeholder ?? t('entry.account')"
      @save="emit('change', $event)"
    />
  </span>
</template>
