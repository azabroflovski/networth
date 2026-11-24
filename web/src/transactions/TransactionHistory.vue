<script setup lang="ts">
import { ref, watch } from "vue";
import ActivityList from "@/activity/ActivityList.vue";
import type { ActivityEvent } from "@/lib/api/types";
import { activityLog } from "@/workspace/activity";
import { t } from "@/lib/i18n";
import { failedToLoad } from "@/app/notice";
import UiDialog from "@/ui/UiDialog.vue";

// What happened to one operation, from the activity log: who wrote it, who
// changed what and when.
const props = defineProps<{ transactionId: string | null }>();
const emit = defineEmits<{ close: [] }>();

const events = ref<ActivityEvent[] | null>(null);
watch(
  () => props.transactionId,
  async (id) => {
    events.value = null;
    if (!id) return;
    const page = await activityLog(undefined, id).catch((e) => (failedToLoad(e), null));
    if (props.transactionId === id) events.value = page?.events ?? [];
  },
  { immediate: true },
);
</script>

<template>
  <UiDialog
    :open="!!transactionId"
    :title="t('transaction.history')"
    wide
    @update:open="(open: boolean) => !open && emit('close')"
  >
    <ActivityList v-if="events?.length" :events="events" plain />
    <p v-else-if="events" class="none">{{ t("transaction.history_empty") }}</p>
  </UiDialog>
</template>

<style scoped>
.none {
  margin: 0;
  color: var(--muted);
}
</style>
