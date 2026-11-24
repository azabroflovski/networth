<script setup lang="ts">
import SettingsIntro from "./SettingsIntro.vue";
import { ref, watch } from "vue";
import ActivityList from "@/activity/ActivityList.vue";
import type { ActivityEvent } from "@/lib/api/types";
import { activityLog } from "@/workspace/activity";
import { t } from "@/lib/i18n";
import { failedToLoad } from "@/app/notice";
import { session } from "@/app/session";
import UiButton from "@/ui/UiButton.vue";
import UiEmpty from "@/ui/UiEmpty.vue";

const events = ref<ActivityEvent[]>([]);
const cursor = ref<string | null>(null);
const loading = ref(false);

async function load(more = false) {
  loading.value = true;
  try {
    const page = await activityLog(more ? (cursor.value ?? undefined) : undefined);
    events.value = more ? [...events.value, ...page.events] : page.events;
    cursor.value = page.next_cursor;
  } catch (e) {
    failedToLoad(e);
  } finally {
    loading.value = false;
  }
}
watch(
  () => session.workspaceId,
  () => load(),
  { immediate: true },
);
</script>

<template>
  <SettingsIntro>{{ t("activity.subtitle") }}</SettingsIntro>

  <UiEmpty v-if="!loading && events.length === 0" line :title="t('activity.empty')" />

  <ActivityList :events="events" />

  <UiButton v-if="cursor" variant="quiet" :disabled="loading" @click="load(true)">
    {{ t("activity.more") }}
  </UiButton>
</template>

<style scoped>
.muted {
  color: var(--muted);
}
</style>
