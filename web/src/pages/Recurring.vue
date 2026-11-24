<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { localDate } from "@/lib/dates";
import { t } from "@/lib/i18n";
import NewRecurringDialog from "@/recurring/NewRecurringDialog.vue";
import RecurringStory from "@/recurring/RecurringStory.vue";
import RecurringTable from "@/recurring/RecurringTable.vue";
import UiAddButton from "@/ui/UiAddButton.vue";
import UiCallout from "@/ui/UiCallout.vue";
import UiEmpty from "@/ui/UiEmpty.vue";
import UiNote from "@/ui/UiNote.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import { retryText, useJob, when } from "@/workspace/jobs";
import { refresh } from "@/workspace/load";
import { store } from "@/workspace/store";

// The recurring payments: what they add up to, the templates, and whether
// the automatic ones went through.
const items = computed(() =>
  store.recurring.toSorted(
    (a, b) =>
      Number(!!a.paused_at) - Number(!!b.paused_at) || a.next_due_on.localeCompare(b.next_due_on),
  ),
);

const creating = ref(false);

// Automatic payments are posted hourly; said only when it tells something: a
// check running, one that failed (with a retry), or one that posted today
// (where an operation nobody wrote came from). A check that posted something
// brings the page up to date.
const hasAuto = computed(() => store.recurring.some((r) => r.auto && !r.paused_at));
const autopay = useJob("recurring.post");
watch(
  () => autopay.job.value?.running,
  (running, before) => before && !running && refresh(),
);
const autopayText = computed(() => {
  const j = autopay.job.value;
  if (!j) return "";
  if (j.running) return t("autopay.running");
  if (!j.last_run_at) return "";
  const at = when(j.last_run_at);
  if (j.failed) return `${t("autopay.failed", { when: at })} ${retryText(j)}`;
  const today = localDate(new Date(j.last_run_at)) === localDate();
  return j.posted && today ? t("autopay.posted", { when: at, n: j.posted }) : "";
});
</script>

<template>
  <UiPageHeader>
    {{ t("nav.recurring") }}
    <template #actions>
      <UiAddButton
        v-if="items.length"
        :label="t('empty.add_recurring')"
        collapse
        @click="creating = true"
      />
    </template>
  </UiPageHeader>

  <RecurringStory />

  <!-- Nothing yet: what this page is for, instead of an empty grid. -->
  <UiEmpty
    v-if="items.length === 0"
    :title="t('recurring.empty_title')"
    :text="t('recurring.empty_text', { due: t('due.title') })"
  >
    <UiAddButton :label="t('empty.add_recurring')" @click="creating = true" />
  </UiEmpty>

  <RecurringTable v-else :items="items" />
  <!-- A check that failed is a problem with a way out; the rest, a quiet
       line. -->
  <UiCallout
    v-if="hasAuto && autopay.job.value?.failed"
    tone="problem"
    class="autopay"
    :action="autopay.job.value.running || autopay.wait.value ? undefined : t('autopay.retry')"
    @act="autopay.run"
  >
    {{ autopayText }}
    <template v-if="autopay.wait.value">
      · {{ t("jobs.wait", { n: autopay.wait.value }) }}</template
    >
  </UiCallout>
  <UiNote v-else-if="hasAuto && autopayText" class="autopay">{{ autopayText }}</UiNote>

  <NewRecurringDialog v-model:open="creating" />
</template>

<style scoped>
.autopay {
  margin-top: var(--space-3);
}
</style>
