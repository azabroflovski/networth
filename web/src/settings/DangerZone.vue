<script setup lang="ts">
import { computed, ref } from "vue";
import { locale, t } from "@/i18n";
import { showError } from "@/notice";
import { workspace } from "@/session";
import UiButton from "@/ui/UiButton.vue";
import UiTextField from "@/ui/UiTextField.vue";
import { cancelDeletion, scheduleDeletion } from "@/workspaces";

const confirm = ref("");
const scheduled = computed(() => workspace.value?.deletion_scheduled_at ?? null);
const when = computed(() =>
  scheduled.value
    ? new Intl.DateTimeFormat(locale.value, { day: "numeric", month: "long" }).format(
        new Date(scheduled.value),
      )
    : "",
);
const fail = (e: unknown) => showError(e, (code) => t("error.save", { code }));

async function schedule() {
  try {
    await scheduleDeletion(confirm.value);
    confirm.value = "";
  } catch (e) {
    fail(e);
  }
}
</script>

<template>
  <template v-if="workspace">
    <div v-if="scheduled" class="scheduled">
      <span>{{ t("settings.deletion_scheduled", { date: when }) }}</span>
      <UiButton @click="cancelDeletion().catch(fail)">{{ t("settings.cancel_deletion") }}</UiButton>
    </div>
    <template v-else>
      <p class="hint">{{ t("settings.delete_hint", { name: workspace.name }) }}</p>
      <form class="delete" @submit.prevent="schedule">
        <UiTextField v-model="confirm" :placeholder="workspace.name" />
        <UiButton type="submit" variant="danger" :disabled="confirm !== workspace.name">
          {{ t("settings.delete_workspace") }}
        </UiButton>
      </form>
    </template>
  </template>
</template>

<style scoped>
.hint {
  max-width: 560px;
  margin: 0 0 var(--space-3);
  color: var(--muted);
}
.delete,
.scheduled {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  max-width: 480px;
}
.scheduled span {
  color: var(--danger);
}
</style>
