<script setup lang="ts">
import { computed, ref } from "vue";
import { useRouter } from "vue-router";
import { isZero } from "@/lib/money";
import { t } from "@/lib/i18n";
import NewDebtDialog from "@/people/NewDebtDialog.vue";
import { mainCurrency } from "@/rates/choice";
import UiLink from "@/ui/UiLink.vue";
import UiMoney from "@/ui/UiMoney.vue";
import { store } from "@/workspace/store";
import { shownBalance, useSidebarRoute } from "./rows";
import SidebarGroup from "./SidebarGroup.vue";
import SidebarRow from "./SidebarRow.vue";

// What is owed: one row per person, a balance per currency (plus when they
// owe me), and the loans. Those with nothing owed wait under "settled", as
// archived accounts do; with nothing owed at all, that is said once.
const router = useRouter();
const { accountLink, isCurrent } = useSidebarRoute();
const creating = ref(false);
const showSettled = ref(false);

const active = computed(() => store.accounts.filter((a) => !a.archived_at));
const loans = computed(() => active.value.filter((a) => a.type === "loan"));
const everyone = computed(() =>
  store.people
    .map((person) => ({
      person,
      accounts: active.value.filter((a) => a.person_id === person.id && !isZero(a.balance)),
      known: active.value.some((a) => a.person_id === person.id),
    }))
    .filter((row) => row.known),
);
const people = computed(() => everyone.value.filter((row) => row.accounts.length));
const settled = computed(() => everyone.value.filter((row) => !row.accounts.length));
</script>

<template>
  <SidebarGroup :title="t('sidebar.debts')" :add-label="t('debt.new_title')" @add="creating = true">
    <p v-if="!people.length && !loans.length" class="none">
      <template v-if="settled.length">
        {{ t("sidebar.no_debts_now") }} ·
        <UiLink :aria-expanded="showSettled" @click="showSettled = !showSettled">{{
          t("sidebar.settled_link", { count: settled.length })
        }}</UiLink>
      </template>
      <template v-else>{{ t("sidebar.no_debts") }}</template>
    </p>
    <SidebarRow
      v-for="{ person, accounts } in people"
      :key="person.id"
      :to="{ name: 'person', params: { id: person.id } }"
      :current="isCurrent('person', person.id)"
    >
      {{ person.name }}
      <template #amount>
        <UiMoney
          v-for="a in accounts"
          :key="a.id"
          :value="shownBalance(a)"
          :currency="a.currency"
          :code="a.currency !== mainCurrency"
        />
      </template>
    </SidebarRow>
    <SidebarRow
      v-for="a in loans"
      :key="a.id"
      :to="accountLink(a)"
      :current="isCurrent('account', a.id)"
    >
      {{ a.name }}
      <template #amount>
        <UiMoney
          :value="shownBalance(a)"
          :currency="a.currency"
          :code="a.currency !== mainCurrency"
        />
      </template>
    </SidebarRow>
    <SidebarRow
      v-if="settled.length && (people.length || loans.length)"
      muted
      class="toggle"
      :aria-expanded="showSettled"
      @click="showSettled = !showSettled"
    >
      {{ t("sidebar.settled", { count: settled.length }) }}
    </SidebarRow>
    <template v-if="showSettled">
      <SidebarRow
        v-for="{ person } in settled"
        :key="person.id"
        :to="{ name: 'person', params: { id: person.id } }"
        :current="isCurrent('person', person.id)"
        muted
      >
        {{ person.name }}
      </SidebarRow>
    </template>
  </SidebarGroup>

  <NewDebtDialog
    v-model:open="creating"
    @created="(p) => router.push({ name: 'person', params: { id: p.id } })"
  />
</template>

<style scoped>
.none {
  margin: 0;
  padding: 6px var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
}
.toggle {
  font-size: var(--text-sm);
}
</style>
