<script setup lang="ts">
import { PhCheck } from "@phosphor-icons/vue";
import { ref } from "vue";
import type { Account } from "@/api/types";
import { t } from "@/i18n";
import NewAccountForm from "@/NewAccountForm.vue";
import UiButton from "@/ui/UiButton.vue";

// The first screen of a new workspace: one step, the first account, right on
// the page rather than a wizard. After it, another account or the operations;
// skipping is always there.
const emit = defineEmits<{ done: [] }>();

const added = ref<Account[]>([]);
const adding = ref(true);

function created(account: Account) {
  added.value.push(account);
  adding.value = false;
}
</script>

<template>
  <section class="welcome">
    <template v-if="!added.length">
      <h2>{{ t("welcome.title") }}</h2>
      <p class="text">{{ t("welcome.text") }}</p>
    </template>
    <ul v-else class="added">
      <li v-for="account in added" :key="account.id">
        <PhCheck class="check" /> {{ t("welcome.added", { name: account.name }) }}
      </li>
    </ul>

    <div v-if="adding" class="panel">
      <NewAccountForm
        :cancel="added.length ? t('edit.cancel') : t('welcome.skip')"
        @created="created"
        @cancel="added.length ? (adding = false) : emit('done')"
      />
    </div>
    <div v-else class="next">
      <UiButton variant="primary" @click="emit('done')">{{ t("welcome.done") }}</UiButton>
      <UiButton @click="adding = true">{{ t("welcome.more") }}</UiButton>
    </div>
  </section>
</template>

<style scoped>
.welcome {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
  max-width: 600px;
}
h2 {
  margin: 0;
  font-size: var(--text-lg);
  font-weight: 600;
}
.text {
  margin: 0;
  color: var(--muted);
}
.panel {
  margin-top: var(--space-2);
  padding: var(--space-4);
  border: 1px solid var(--rule-strong);
  border-radius: var(--radius);
}
.added {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
  margin: 0;
  padding: 0;
  list-style: none;
}
.added li {
  display: flex;
  align-items: center;
  gap: var(--space-2);
}
.check {
  color: var(--income);
}
.next {
  display: flex;
  gap: var(--space-2);
}
</style>
