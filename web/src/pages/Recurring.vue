<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { localDate } from "@/lib/dates";
import { sentences, t } from "@/lib/i18n";
import RecurringDialog from "@/recurring/RecurringDialog.vue";
import RecurringStory from "@/recurring/RecurringStory.vue";
import DueList from "@/recurring/DueList.vue";
import { payableNow } from "@/recurring/due";
import RecurringList from "@/recurring/RecurringList.vue";
import UiCallout from "@/ui/UiCallout.vue";
import UiColumn from "@/ui/UiColumn.vue";
import UiAddCard from "@/ui/UiAddCard.vue";
import UiNote from "@/ui/UiNote.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import UiSection from "@/ui/UiSection.vue";
import { retryText, useJob, when } from "@/workspace/jobs";
import { refresh } from "@/workspace/load";
import { store } from "@/workspace/store";

// The recurring payments, a column of cards: what they add up to, adding
// one first, the payments waiting (as on the home page), the templates by
// kind, and whether the automatic ones went through.
const items = computed(() => store.recurring);
const due = computed(() => payableNow());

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
  if (j.failed) return sentences(t("autopay.failed", { when: at }), retryText(j));
  const today = localDate(new Date(j.last_run_at)) === localDate();
  return j.posted && today ? t("autopay.posted", { when: at, n: j.posted }) : "";
});
</script>

<template>
  <UiColumn>
    <UiPageHeader>{{ t("nav.recurring") }}</UiPageHeader>

    <RecurringStory />

    <UiAddCard
      :title="t('recurring.new_title')"
      :hint="items.length ? undefined : t('recurring.empty', { due: t('due.title') })"
      @click="creating = true"
    />

    <UiSection v-if="due.length" :title="t('due.title')">
      <DueList :due="due" />
    </UiSection>

    <RecurringList :items="items" />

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

    <RecurringDialog v-model:open="creating" />
  </UiColumn>
</template>

<style scoped>
.autopay {
  margin-top: var(--space-5);
}
</style>
