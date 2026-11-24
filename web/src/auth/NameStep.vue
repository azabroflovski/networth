<script setup lang="ts">
import { t } from "@/lib/i18n";
import UiField from "@/ui/UiField.vue";
import UiTextField from "@/ui/UiTextField.vue";

// A new email: the name the account goes by.
defineProps<{ email: string; error?: string }>();
const name = defineModel<string>({ required: true });
</script>

<template>
  <p class="text">{{ t("auth.name_text", { email }) }}</p>
  <UiField :label="t('auth.name')" :error="error">
    <UiTextField
      v-model="name"
      autocomplete="name"
      enterkeyhint="go"
      :placeholder="t('auth.name_placeholder')"
      :invalid="!!error"
    />
  </UiField>
</template>

<style scoped>
.text {
  margin: calc(-1 * var(--space-2)) 0 0;
  color: var(--secondary);
}
</style>
