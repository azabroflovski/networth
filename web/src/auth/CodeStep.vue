<script setup lang="ts">
import { t } from "@/lib/i18n";
import UiField from "@/ui/UiField.vue";
import UiTextField from "@/ui/UiTextField.vue";

// The code sent to the email: six digits, which sign in by themselves.
defineProps<{ email: string; error?: string }>();
const code = defineModel<string>({ required: true });
</script>

<template>
  <p class="text">{{ t("auth.code_sent", { email }) }}</p>
  <UiField :label="t('auth.code')" :error="error" :hint="t('auth.code_hint')">
    <UiTextField
      v-model="code"
      class="code"
      inputmode="numeric"
      pattern="[0-9]*"
      autocomplete="one-time-code"
      enterkeyhint="go"
      maxlength="6"
      placeholder="000000"
      :invalid="!!error"
    />
  </UiField>
</template>

<style scoped>
.text {
  margin: calc(-1 * var(--space-2)) 0 0;
  color: var(--secondary);
}
.code {
  letter-spacing: 0.3em;
  font-variant-numeric: tabular-nums;
}
</style>
