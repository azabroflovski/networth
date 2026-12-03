<script setup lang="ts">
import { PhCaretLeft } from "@phosphor-icons/vue";
import { computed } from "vue";
import { RouterLink, useRoute, useRouter } from "vue-router";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import BalanceForm from "@/accounts/BalanceForm.vue";
import NotFoundPlace from "@/app/NotFoundPlace.vue";
import UiColumn from "@/ui/UiColumn.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";

// Changing a balance is a page of its own, as the account's rows lead on:
// the way back to the account above, the form under the title.
const route = useRoute();
const router = useRouter();
const account = computed(() =>
  store.accounts.find((a) => a.id === route.params.id && !a.archived_at),
);
const back = () => router.push({ name: "account", params: { id: route.params.id as string } });
</script>

<template>
  <UiColumn v-if="account">
    <RouterLink class="back" :to="{ name: 'account', params: { id: account.id } }">
      <PhCaretLeft />{{ account.name }}
    </RouterLink>
    <UiPageHeader>{{ t("balance.heading") }}</UiPageHeader>
    <BalanceForm :account="account" @done="back" />
  </UiColumn>
  <NotFoundPlace v-else :title="t('account.not_found')" />
</template>

<style scoped>
/* Quiet, over the title: where one came from. */
.back {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  margin-bottom: var(--space-2);
  color: var(--muted);
  text-decoration: none;
}
.back:hover {
  color: var(--fg);
}
</style>
