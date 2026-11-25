<script setup lang="ts">
import { PhPlus, PhUser } from "@phosphor-icons/vue";
import { computed, ref } from "vue";
import { useRouter } from "vue-router";
import { newAccountDialog } from "@/accounts/NewAccountDialog.vue";
import { kindIcon } from "@/accounts/kinds";
import { isMoneyAccount, shownBalance } from "@/accounts/own";
import { t } from "@/lib/i18n";
import { owing, plain, stateOf } from "@/people/debt";
import NewDebtDialog from "@/people/NewDebtDialog.vue";
import { mainCurrency } from "@/rates/choice";
import UiMoney from "@/ui/UiMoney.vue";
import UiSection from "@/ui/UiSection.vue";
import UiTile from "@/ui/UiTile.vue";
import { store } from "@/workspace/store";

// Where the money is, at a glance: a tile per account with its balance, and
// who owes what; each section's title leads to its page, a dashed tile at
// its end adds one more. A long list shows its first few and says how many
// more. Debts are offered even with none yet.
const SHOWN = 6;
const router = useRouter();
const creatingDebt = ref(false);

const accounts = computed(() => store.accounts.filter((a) => isMoneyAccount(a) && !a.archived_at));
const debts = computed(() => owing(store.people, store.accounts));
const more = (n: number) => (n > SHOWN ? n - SHOWN + 1 : 0);
</script>

<template>
  <UiSection v-if="accounts.length" :title="t('sidebar.accounts')" :to="{ name: 'accounts' }">
    <div class="tiles">
      <UiTile
        v-for="a in accounts.slice(0, more(accounts.length) ? SHOWN - 1 : SHOWN)"
        :key="a.id"
        :to="{ name: 'account', params: { id: a.id } }"
        :icon="kindIcon(a.type)"
        :label="a.name"
      >
        <UiMoney
          :value="shownBalance(a)"
          :currency="a.currency"
          :code="a.currency !== mainCurrency"
        />
      </UiTile>
      <UiTile
        v-if="more(accounts.length)"
        :to="{ name: 'accounts' }"
        :label="t('sidebar.accounts')"
      >
        +{{ more(accounts.length) }}
      </UiTile>
      <UiTile add :icon="PhPlus" @click="newAccountDialog.open = true">
        {{ t("account.new_title") }}
      </UiTile>
    </div>
  </UiSection>

  <UiSection v-if="accounts.length" :title="t('sidebar.debts')" :to="{ name: 'debts' }">
    <div class="tiles">
      <UiTile
        v-for="{ person, accounts: owed } in debts"
        :key="person.id"
        :to="{ name: 'person', params: { id: person.id } }"
        :icon="PhUser"
        :label="`${person.name} · ${t(`person.after.${stateOf(owed[0]!.balance)}`)}`"
      >
        <UiMoney
          v-for="a in owed"
          :key="a.id"
          :value="plain(a.balance)"
          :currency="a.currency"
          :code="a.currency !== mainCurrency"
        />
      </UiTile>
      <UiTile add :icon="PhPlus" @click="creatingDebt = true">{{ t("debt.new") }}</UiTile>
    </div>
    <NewDebtDialog
      v-model:open="creatingDebt"
      @created="(p) => router.push({ name: 'person', params: { id: p.id } })"
    />
  </UiSection>
</template>

<style scoped>
.tiles {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(180px, 1fr));
  gap: var(--space-3);
}
</style>
