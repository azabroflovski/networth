<script setup lang="ts">
import { PhArrowUUpLeft } from "@phosphor-icons/vue";
import { computed, nextTick, ref, watch } from "vue";
import type { Total, Transaction } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import { exponentOf } from "@/lib/money";
import UiLoading from "@/ui/UiLoading.vue";
import { estimates } from "@/workspace/rates";
import { store } from "@/workspace/store";
import DayHead from "./DayHead.vue";
import { title } from "./describe";
import EntryForm from "./EntryForm.vue";
import { listRows, spentByDay } from "./list";
import { toRow } from "./rows";
import { accountById } from "./targets";
import TransactionHistory from "./TransactionHistory.vue";
import TransactionRow from "./TransactionRow.vue";
import { useCellEditing } from "./useCellEditing";
import { useUndoDelete } from "./useUndoDelete";

// The operations, by day (by currency when sorted by amount), each day under
// its heading. On an account's page, `balance` is the account's today: each
// row says the balance after it.
const props = defineProps<{
  transactions: Transaction[];
  accountId?: string;
  balance?: string;
  byAmount?: boolean;
}>();

const cells = useCellEditing(() => props.transactions);
const { pending, removeLater, undo } = useUndoDelete();

function removeRow(tx: Transaction) {
  cells.cancel();
  removeLater(tx);
}

const rows = computed(() => {
  const currency = accountById(props.accountId ?? null)?.currency;
  return listRows(
    props.transactions.filter((tx) => tx.id !== pending.value?.tx.id),
    {
      accountId: props.accountId,
      balance: props.balance,
      byAmount: props.byAmount,
      exponent: currency ? exponentOf(currency) : undefined,
    },
  );
});

const spent = computed(() => spentByDay(rows.value.map((r) => r.row)));

// A day spent in several currencies says it in the base one, an estimate by
// that day's rates (the currencies apart a click away); without a rate for
// each, in every currency.
const dayEstimates = ref(new Map<string, Total>());
watch(
  () =>
    [...spent.value]
      .filter(([, sums]) => sums.length > 1)
      .map(([on, amounts]) => ({ on, amounts })),
  async (groups) => {
    const found = await estimates(groups).catch(() => []);
    const next = new Map<string, Total>();
    groups.forEach((g, i) => found[i] && next.set(g.on, found[i]));
    dayEstimates.value = next;
  },
  { immediate: true, deep: true },
);
const dayEstimate = (date: string) => {
  const estimate = dayEstimates.value.get(date);
  return estimate && !estimate.missing.length ? estimate : null;
};

// The row's history, in a window.
const history = ref<string | null>(null);

const deletedTitle = computed(() => {
  const tx = props.transactions.find((x) => x.id === pending.value?.tx.id);
  return tx ? title(toRow(tx)) : "";
});

// What was just written comes into view, if the list is long.
const table = ref<HTMLElement>();
watch(
  () => store.fresh,
  async (ids) => {
    if (!ids.length) return;
    await nextTick();
    table.value?.querySelector(`[data-id="${ids[0]}"]`)?.scrollIntoView({ block: "nearest" });
  },
);
</script>

<template>
  <div ref="table" class="table" :class="{ 'with-balance': accountId }">
    <div v-if="rows.length === 0" class="empty">
      <UiLoading v-if="store.loading" />
      <slot v-else name="empty">{{ t("list.empty") }}</slot>
    </div>

    <template v-for="({ tx, row, balanceAfter, firstOfDay }, i) in rows" :key="tx.id">
      <DayHead
        v-if="firstOfDay"
        :date="row.date"
        :currency="byAmount ? row.money.currency : undefined"
        :spent="spent.get(row.date) ?? []"
        :estimate="dayEstimate(row.date)"
        :balance="
          accountId && balance && !byAmount ? (i === 0 ? t('list.balance') : '') : undefined
        "
      />
      <EntryForm
        v-if="cells.formEditing.value === tx.id"
        :transaction="tx"
        class="row-form"
        @close="cells.formEditing.value = null"
      />
      <TransactionRow
        v-else
        :tx="tx"
        :row="row"
        :cells="cells"
        :balance-after="balanceAfter"
        :account-id="accountId"
        :by-amount="byAmount"
        @remove="removeRow(tx)"
        @history="history = tx.id"
      />
    </template>
  </div>

  <TransactionHistory :transaction-id="history" @close="history = null" />

  <div v-if="pending" class="toast" role="status">
    <span>{{ t("toast.deleted", { title: deletedTitle }) }}</span>
    <button type="button" @click="undo"><PhArrowUUpLeft /> {{ t("toast.undo") }}</button>
  </div>
</template>

<style scoped>
.table {
  --cols: minmax(0, 1.5fr) minmax(0, 1fr) minmax(0, 1fr) 170px 28px;
}
.table.with-balance {
  --cols: minmax(0, 1.7fr) minmax(0, 1fr) 150px 150px 28px;
}
.table > .day-head:first-child {
  padding-top: 0;
}
/* The form editing a row takes its place, with air around it. */
.row-form {
  margin: var(--space-2) 0;
}
/* Lined up with the page title: there is no table to indent it into. */
.empty {
  margin: 0;
  color: var(--muted);
}
.toast {
  position: fixed;
  bottom: var(--space-5);
  left: 50%;
  translate: -50% 0;
  display: flex;
  align-items: center;
  gap: var(--space-4);
  padding: var(--space-2) var(--space-2) var(--space-2) var(--space-4);
  border-radius: var(--radius);
  background: var(--fg);
  color: var(--bg);
}
.toast button {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  padding: var(--space-1) var(--space-3);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: inherit;
  font-weight: 600;
  cursor: pointer;
}
.toast button:hover {
  background: rgb(127 127 127 / 0.25);
}
</style>
