<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref, watch } from "vue";
import { useRoute } from "vue-router";
import { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import { isOpenOwn } from "@/accounts/own";
import { session } from "@/app/session";
import { inlineField } from "@/command/palette";
import Composer from "@/composer/Composer.vue";
import { againTexts } from "@/composer/describe";
import { worthByCurrency as worth, unrated } from "@/home/networth";
import NetWorthHead from "@/home/NetWorthHead.vue";
import RecentList from "@/home/RecentList.vue";
import type { Transaction } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import DueLine from "@/recurring/DueLine.vue";
import Soon from "@/recurring/Soon.vue";
import UiAddButton from "@/ui/UiAddButton.vue";
import UiCallout from "@/ui/UiCallout.vue";
import UiEmpty from "@/ui/UiEmpty.vue";
import { failedToLoad } from "@/app/notice";
import { store } from "@/workspace/store";
import { recentTransactions } from "@/workspace/transactions";

// The home page opens on how much there is and is the box to write or find
// anything. Under the figure the box, the payments due (a click pays one in
// the box) and the latest few operations. The rest is on its pages.
const route = useRoute();
const field = ref<InstanceType<typeof Composer>>();

onMounted(() => {
  inlineField.value = field.value ?? null;
  // Not on a phone: the keyboard would cover the page as it opens.
  if (matchMedia("(pointer: fine)").matches) field.value?.focus();
});
onUnmounted(() => (inlineField.value = null));

const hasAccount = computed(() => store.accounts.some(isOpenOwn));

// The latest operations, shown and offered to write again; again after
// anything is written.
const recent = ref<Transaction[]>([]);
watch(
  [() => store.netWorth, () => session.workspaceId],
  async () => {
    recent.value = await recentTransactions(8).catch((e) => {
      failedToLoad(e);
      return recent.value;
    });
  },
  { immediate: true },
);
// What was written lately, as it would be typed again.
const again = computed(() => againTexts(recent.value));
</script>

<template>
  <div class="home">
    <NetWorthHead />

    <Composer ref="field" :placeholder="t('home.placeholder')" :recent="again" />

    <UiEmpty
      v-if="!hasAccount"
      :title="t('empty.transactions')"
      :text="t('empty.transactions_no_account')"
    >
      <UiAddButton :label="t('empty.add_account')" @click="newAccountDialog.open = true" />
    </UiEmpty>
    <!-- What is waiting and what comes this week: two sentences of one
         short paragraph, not two blocks. -->
    <div v-else class="home-due">
      <DueLine />
      <Soon />
    </div>

    <!-- The net worth is told by currency for want of a rate: say how to
         make it one figure. -->
    <UiCallout
      v-if="worth.length > 1 && unrated.length"
      :action="t('callout.add_rate')"
      :to="{ query: { ...route.query, settings: 'rates' } }"
    >
      {{ t("callout.no_rate_home", { codes: unrated.join(", ") }) }}
    </UiCallout>

    <RecentList v-if="hasAccount" :recent="recent" />
  </div>
</template>

<style scoped>
.home {
  display: flex;
  flex-direction: column;
  gap: var(--space-4);
  max-width: 640px;
  margin: 0 auto;
  padding-top: 22vh;
}
.home-due {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--space-2);
  text-align: center;
}
.home-due:empty {
  display: none;
}
@media (max-width: 720px) {
  .home {
    padding-top: 12vh;
  }
}
</style>
