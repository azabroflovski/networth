<script setup lang="ts">
import { PhArchive, PhArrowCounterClockwise, PhScales, PhTrash } from "@phosphor-icons/vue";
import { computed, nextTick, ref, watch } from "vue";
import { RouterLink, useRoute, useRouter } from "vue-router";
import { ask } from "@/confirm";
import type { Account, AccountActivity, AccountRemoval } from "@/api/types";
import RemoveAccountDialog from "@/RemoveAccountDialog.vue";
import {
  accountActivity,
  adjust,
  exponentOf,
  loadMoreTransactions,
  loadTransactions,
  store,
  transactions,
  accountRemoval,
  deleteAccount,
  updateAccount,
} from "@/data";
import { t } from "@/i18n";
import { negate } from "@/money";
import { usePeriod } from "@/period";
import { showError } from "@/notice";
import UiAddButton from "@/ui/UiAddButton.vue";
import NotFoundPlace from "@/NotFoundPlace.vue";
import EmptyMonth from "@/operations/EmptyMonth.vue";
import NothingFound from "@/operations/NothingFound.vue";
import EntryForm from "@/operations/EntryForm.vue";
import FilterBar from "@/operations/FilterBar.vue";
import { useFilters } from "@/operations/filters";
import OperationTable from "@/operations/OperationTable.vue";
import { LIABILITY_TYPES } from "@/operations/rows";
import DueList from "@/recurring/DueList.vue";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import { type MenuItem } from "@/ui/UiMenu.vue";
import UiSettingsMenu from "@/ui/UiSettingsMenu.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";

const route = useRoute();
const router = useRouter();
const { period, allTime, range, setAllTime } = usePeriod();
const { active: filtered, params, sort } = useFilters();
const entry = ref<InstanceType<typeof EntryForm>>();

const account = computed(() => store.accounts.find((a) => a.id === route.params.id));
const exponent = computed(() => exponentOf(account.value?.currency ?? ""));
const liability = computed(() => !!account.value && LIABILITY_TYPES.has(account.value.type));
// The API speaks in the natural sign of the account; debts are shown negative.
const shown = (amount: string) => (liability.value ? negate(amount) : amount);
const balance = computed(() => shown(account.value?.balance ?? "0"));

const activity = ref<AccountActivity | null>(null);
const fail = (e: unknown) => showError(e, (code) => t("error.load", { code }));

watch(
  [range, () => account.value?.id, params, sort],
  () => {
    if (!account.value) return;
    const account_id = account.value.id;
    loadTransactions({ ...range.value, ...params.value, account_id, sort: sort.value }).catch(fail);
  },
  { immediate: true },
);

watch(
  [period, () => account.value?.id, () => account.value?.balance],
  async () => {
    activity.value = null;
    if (!period.value || !account.value) return;
    const { from, to } = period.value;
    activity.value = await accountActivity(account.value.id, from, to).catch((e) => {
      fail(e);
      return null;
    });
  },
  { immediate: true },
);

const summary = computed(() => {
  const a = activity.value;
  if (!a) return null;
  const [up, down] = liability.value ? [a.outflow, a.inflow] : [a.inflow, a.outflow];
  return {
    start: shown(a.opening_balance),
    income: up,
    outgo: negate(down),
    end: shown(a.closing_balance),
  };
});

const list = computed(() =>
  transactions.value.filter(
    (tx) =>
      (!period.value ||
        (period.value.from <= tx.occurred_on && tx.occurred_on <= period.value.to)) &&
      tx.entries.some((e) => e.account_id === account.value?.id),
  ),
);

const saveError = (e: unknown) => showError(e, (code) => t("error.save", { code }));
const rename = (name: string) =>
  account.value && updateAccount(account.value.id, { name }).catch(saveError);
// Rare and weighty, the account's own actions live in its ⋯, not by the
// balance: archiving asks first (a menu has no room for an inline "sure?"),
// bringing back does not, deleting opens the choice of what becomes of it.
async function archive() {
  const a = account.value;
  if (!a) return;
  const sure = await ask({
    title: t("account.archive_title", { name: a.name }),
    text: t("account.archive_text"),
    confirm: t("account.archive"),
  });
  if (sure) await updateAccount(a.id, { archived: true }).catch(saveError);
}

const unarchive = () =>
  account.value && updateAccount(account.value.id, { archived: false }).catch(saveError);

const accountMenu = computed<MenuItem[]>(() => [
  account.value?.archived_at
    ? { label: t("account.unarchive"), icon: PhArrowCounterClockwise, select: unarchive }
    : { label: t("account.archive"), icon: PhArchive, select: archive },
  "separator",
  { label: t("account.delete_more"), icon: PhTrash, danger: true, select: removeAccount },
]);

// An empty account (an input mistake) goes after a plain "sure?"; one with
// history opens the choice of what becomes of its operations.
const removal = ref<{ account: Account; preview: AccountRemoval } | null>(null);
const removing = ref(false);

async function removeAccount() {
  const a = account.value;
  if (!a) return;
  const preview = await accountRemoval(a.id).catch(saveError);
  if (!preview) return;
  if (!preview.empty) {
    removal.value = { account: a, preview };
    removing.value = true;
    return;
  }
  const sure = await ask({
    title: t("account.delete_title", { name: a.name }),
    text: t("account.delete_text"),
    confirm: t("account.delete"),
    danger: true,
  });
  if (!sure) return;
  await deleteAccount(a.id).then(leave, saveError);
}

const leave = () => router.push({ name: "operations" });

const reconciling = ref(false);
const actual = ref<string | null>(null);
const reconcileBox = ref<HTMLElement>();

async function startReconcile() {
  actual.value = balance.value;
  reconciling.value = true;
  await nextTick();
  reconcileBox.value?.querySelector("input")?.select();
}

async function saveReconcile() {
  if (!account.value || actual.value === null) return;
  try {
    await adjust(account.value.id, shown(actual.value));
    reconciling.value = false;
  } catch (e) {
    showError(e, (code) => t("error.save", { code }));
  }
}
</script>

<template>
  <template v-if="account">
    <UiPageHeader>
      <UiInlineText :value="account.name" :disabled="!!account.person_id" @save="rename" />
      <template #subtitle>
        {{ t(`account_type.${account.type}`) }} · {{ account.currency }}
        <template v-if="account.person_id">
          ·
          <RouterLink :to="{ name: 'person', params: { id: account.person_id } }">{{
            t("person.all_debts")
          }}</RouterLink>
        </template>
        <template v-if="account.archived_at"> · {{ t("account.archived") }}</template>
      </template>
      <template #actions>
        <UiAddButton :label="t('action.record')" @click="entry?.open()" />
        <UiSettingsMenu :items="accountMenu" :label="t('account.settings')" />
      </template>
    </UiPageHeader>

    <section class="summary">
      <div class="balance">
        <UiMoney
          :value="balance"
          :currency="account.currency"
          :exponent="exponent"
          :class="{ negative: balance.startsWith('-') }"
        />
        <template v-if="!reconciling">
          <UiButton v-if="!account.archived_at" variant="quiet" @click="startReconcile">
            <PhScales /> {{ t("account.reconcile") }}
          </UiButton>
        </template>
        <form
          v-else
          ref="reconcileBox"
          class="reconcile"
          @submit.prevent="saveReconcile"
          @keydown.esc="reconciling = false"
        >
          <span class="muted">{{ t("account.reconcile_hint") }}</span>
          <UiAmountField v-model="actual" :exponent="exponent" :currency="account.currency" />
          <UiButton type="submit" variant="primary">{{ t("account.reconcile_save") }}</UiButton>
          <UiButton @click="reconciling = false">{{ t("edit.cancel") }}</UiButton>
        </form>
      </div>
      <p v-if="summary && !filtered && !allTime" class="period muted">
        <span v-for="key in ['start', 'income', 'outgo', 'end'] as const" :key="key">
          {{ t(`account.month_${key === "income" ? "in" : key === "outgo" ? "out" : key}`) }}
          <UiMoney
            :value="summary[key]"
            :currency="account.currency"
            :exponent="exponent"
            hide-code
          />
        </span>
      </p>
    </section>

    <EntryForm ref="entry" :account-id="account.id" />
    <DueList :account-id="account.id" />
    <FilterBar />
    <OperationTable
      :transactions="list"
      :account-id="account.id"
      :balance="filtered || allTime ? undefined : summary?.end"
      :partial="!!store.nextCursor"
      :all-time="allTime"
      :by-amount="sort !== 'date'"
    >
      <template #empty>
        <NothingFound v-if="filtered || allTime" :all-time="allTime" @all-time="setAllTime" />
        <EmptyMonth v-else :account-id="account.id" />
      </template>
    </OperationTable>
    <UiButton v-if="store.nextCursor" class="more" @click="loadMoreTransactions().catch(fail)">
      {{ t("filter.more") }}
    </UiButton>
  </template>
  <NotFoundPlace v-else :title="t('account.not_found')" />
  <!-- Outside the account's block: deleting it must not unmount the dialog
       before it reports back. -->
  <RemoveAccountDialog
    v-if="removal"
    v-model:open="removing"
    :account="removal.account"
    :removal="removal.preview"
    @deleted="leave"
  />
</template>

<style scoped>
.more {
  margin-top: var(--space-3);
}
.summary {
  margin-bottom: var(--space-5);
}
.balance {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  font-size: 24px;
  font-weight: 600;
}
.balance > :deep(button) {
  font-size: var(--text);
  font-weight: 400;
}
.balance .negative {
  color: var(--danger);
}
.reconcile {
  display: grid;
  grid-template-columns: auto 180px auto auto;
  align-items: center;
  gap: var(--space-2);
  font-size: var(--text);
  font-weight: 400;
}
.period {
  display: flex;
  gap: var(--space-4);
  margin: var(--space-1) 0 0;
}
.muted {
  color: var(--muted);
}
:deep(.subtitle) a {
  color: var(--accent);
  text-decoration: none;
}
</style>
