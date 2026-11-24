<script setup lang="ts">
import { PhCheck } from "@phosphor-icons/vue";
import { t } from "@/lib/i18n";
import UiField from "@/ui/UiField.vue";
import UiPinInput from "@/ui/UiPinInput.vue";

// The code sent to the email: six digits in cells, which sign in by
// themselves once all are there.
// `state`: checking it, then right (said for a moment before the app opens).
defineProps<{ email: string; error?: string; state?: "checking" | "right" | null }>();
const code = defineModel<string>({ required: true });
</script>

<template>
  <p class="text">{{ t("auth.code_sent", { email }) }}</p>
  <UiField :label="t('auth.code')" :error="error">
    <UiPinInput v-model="code" :invalid="!!error" :state="state" />
    <template #hint>
      <span v-if="state === 'right'" class="right"><PhCheck /> {{ t("auth.code_right") }}</span>
      <template v-else-if="state === 'checking'">{{ t("auth.code_checking") }}</template>
      <template v-else>{{ t("auth.code_hint") }}</template>
    </template>
  </UiField>
</template>

<style scoped>
.text {
  margin: calc(-1 * var(--space-2)) 0 0;
  color: var(--secondary);
}
.right {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  color: var(--income);
}
</style>
