<script setup lang="ts">
import { t } from "@/lib/i18n";
import UiField from "@/ui/UiField.vue";
import UiPinInput from "@/ui/UiPinInput.vue";

// The code sent to the email: six digits in cells, which sign in by
// themselves once all are there.
defineProps<{ email: string; error?: string }>();
const code = defineModel<string>({ required: true });
</script>

<template>
  <p class="text">{{ t("auth.code_sent", { email }) }}</p>
  <UiField :label="t('auth.code')" :error="error" :hint="t('auth.code_hint')">
    <UiPinInput v-model="code" :invalid="!!error" />
  </UiField>
</template>

<style scoped>
.text {
  margin: calc(-1 * var(--space-2)) 0 0;
  color: var(--secondary);
}
</style>
