<script setup lang="ts">
import { PhArrowRight } from "@phosphor-icons/vue";
import { computed, nextTick, ref } from "vue";
import { RouterLink } from "vue-router";
import type { DuePayment } from "@/api/types";
import { exponentOf, payRecurring, remove, skipRecurring, store, unskipRecurring } from "@/data";
import { formatDay, localDate, shiftDays } from "@/dates";
import { locale, t } from "@/i18n";
import { negate } from "@/money";
import { failedToSave, showInfo } from "@/notice";
import { categoryName } from "@/operations/options";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiMoney from "@/ui/UiMoney.vue";

// Payments to mark, as a short to-do list: the circle marks one paid (with
// undo), the amount can be changed first, skipping is on hover. Later dates
// of this month are one quiet line under it. One item per template: its
// oldest unmarked date, the only one that can be paid.
const props = defineProps<{ accountId?: string }>();

const today = localDate();

const items = computed(() => {
  const byTemplate = new Map<string, { due: DuePayment; count: number }>();
  for (const d of store.due) {
    const r = d.recurring;
    if (props.accountId && r.account_id !== props.accountId && r.to_account_id !== props.accountId)
      continue;
    const seen = byTemplate.get(r.id);
    if (seen) seen.count += 1;
    else byTemplate.set(r.id, { due: d, count: 1 });
  }
  return [...byTemplate.values()].toSorted((a, b) => a.due.due_on.localeCompare(b.due.due_on));
});
const now = computed(() => items.value.filter((i) => i.due.due_on <= today));
const later = computed(() => items.value.filter((i) => i.due.due_on > today));
const waiting = computed(() => now.value.reduce((sum, i) => sum + i.count, 0));

// Amounts typed before marking, by template.
const amounts = ref<Record<string, string | null>>({});
const editing = ref<string | null>(null);
const busy = ref<string | null>(null);
const list = ref<HTMLElement>();

const amountOf = (d: DuePayment) => amounts.value[d.recurring.id] ?? d.recurring.amount ?? null;

async function editAmount(d: DuePayment) {
  amounts.value[d.recurring.id] = amountOf(d);
  editing.value = d.recurring.id;
  await nextTick();
  list.value?.querySelector<HTMLInputElement>(`[data-id="${d.recurring.id}"] input`)?.focus();
}

const accountName = (id: string | null | undefined) =>
  store.accounts.find((a) => a.id === id)?.name ?? "";

const title = (d: DuePayment) =>
  d.recurring.description ??
  (categoryName(d.recurring.category_id ?? null) || t(`type.${d.recurring.type}`));

function when(date: string) {
  if (date === today) return t("date.today_short");
  if (date === shiftDays(today, -1)) return t("date.yesterday_short");
  return formatDay(date, locale.value);
}

const signed = (d: DuePayment, value: string) =>
  d.recurring.type === "income" ? value : negate(value);

async function pay(d: DuePayment) {
  const amount = amountOf(d);
  if (!amount || busy.value) return;
  busy.value = d.recurring.id;
  try {
    const tx = await payRecurring(d, amount !== d.recurring.amount ? { amount } : {});
    delete amounts.value[d.recurring.id];
    editing.value = null;
    showInfo(t("due.paid", { title: title(d) }), {
      label: t("toast.undo"),
      run: () => remove(tx).catch(failedToSave),
    });
  } catch (e) {
    failedToSave(e);
  } finally {
    busy.value = null;
  }
}

async function skip(d: DuePayment) {
  busy.value = d.recurring.id;
  try {
    await skipRecurring(d);
    showInfo(t("due.skipped", { title: title(d) }), {
      label: t("toast.undo"),
      run: () => unskipRecurring(d.recurring, d.due_on).catch(failedToSave),
    });
  } catch (e) {
    failedToSave(e);
  } finally {
    busy.value = null;
  }
}
</script>

<template>
  <section v-if="now.length" ref="list" class="due">
    <header class="head">
      <span class="label"> {{ t("due.title") }} <span class="count">{{ waiting }}</span> </span>
      <RouterLink :to="{ name: 'recurring' }" class="all">
        {{ t("due.all") }} <PhArrowRight :size="12" />
      </RouterLink>
    </header>

    <div
      v-for="{ due, count } in now"
      :key="due.recurring.id"
      class="item"
      :data-id="due.recurring.id"
    >
      <div class="about">
        <span class="title">
          {{ title(due) }}
          <span v-if="count > 1" class="muted">×{{ count }}</span>
        </span>
        <span class="meta">
          <span :class="{ overdue: due.due_on < today }">{{ when(due.due_on) }}</span>
          <template v-if="!accountId"> · {{ accountName(due.recurring.account_id) }}</template>
        </span>
      </div>
      <span class="amount">
        <UiAmountField
          v-if="editing === due.recurring.id || !amountOf(due)"
          v-model="amounts[due.recurring.id]"
          :exponent="exponentOf(due.recurring.currency)"
          :currency="due.recurring.currency"
          placeholder="0"
          @focus="editing = due.recurring.id"
          @blur="editing = null"
          @keydown.enter.prevent="pay(due)"
          @keydown.esc="editing = null"
        />
        <button v-else type="button" class="value" @click="editAmount(due)">
          <UiMoney
            :value="signed(due, amountOf(due) ?? '0')"
            :currency="due.recurring.currency"
            :exponent="exponentOf(due.recurring.currency)"
            :signed="due.recurring.type === 'income'"
            :class="{ income: due.recurring.type === 'income' }"
          />
        </button>
      </span>
      <div class="actions">
        <UiButton
          variant="link"
          :disabled="!amountOf(due) || busy === due.recurring.id"
          @click="pay(due)"
        >
          {{ t("due.record") }}
        </UiButton>
        <UiButton
          variant="link"
          class="muted"
          :disabled="busy === due.recurring.id"
          @click="skip(due)"
        >
          {{ t("due.skip") }}
        </UiButton>
      </div>
    </div>

    <p v-if="later.length" class="later">
      {{ t("due.later") }}:
      <template v-for="({ due }, i) in later" :key="due.recurring.id">
        <RouterLink :to="{ name: 'recurring' }">{{ title(due) }}</RouterLink>
        {{ formatDay(due.due_on, locale) }}<template v-if="i < later.length - 1"> · </template>
      </template>
    </p>
  </section>

  <p v-else-if="later.length" class="later alone">
    {{ t("due.upcoming") }}:
    <template v-for="({ due }, i) in later" :key="due.recurring.id">
      <RouterLink :to="{ name: 'recurring' }">{{ title(due) }}</RouterLink>
      {{ formatDay(due.due_on, locale) }}<template v-if="i < later.length - 1"> · </template>
    </template>
  </p>
</template>

<style scoped>
/* A frame of its own, as "Getting started" has: what waits for a decision. */
.due {
  margin-bottom: var(--space-5);
  padding: var(--space-3) var(--space-4) var(--space-2);
  border: 1px solid var(--rule-strong);
  border-radius: var(--radius);
}
.head {
  display: flex;
  flex-wrap: wrap;
  justify-content: space-between;
  align-items: baseline;
  gap: var(--space-1) var(--space-3);
  margin-bottom: var(--space-2);
}
.label {
  font-weight: 600;
}
.count {
  margin-left: var(--space-1);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 400;
}
.all {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  color: var(--muted);
  font-size: var(--text-sm);
  text-decoration: none;
}
.all:hover {
  color: var(--fg);
}
.item {
  display: flex;
  align-items: center;
  gap: var(--space-4);
  padding: var(--space-2) 0;
}
/* Lines only between payments: the frame already holds them. */
.item + .item {
  border-top: 1px solid var(--rule);
}
.about {
  display: flex;
  flex: 1;
  flex-direction: column;
  min-width: 0;
}
.title {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.meta {
  color: var(--muted);
  font-size: var(--text-sm);
}
.overdue {
  color: var(--danger);
}
.muted {
  color: var(--muted);
}
.amount {
  flex: none;
  width: 160px;
  text-align: right;
}
.value {
  padding: 2px var(--space-2);
  border: 1px solid transparent;
  border-radius: var(--radius);
  background: none;
  color: inherit;
  font: inherit;
  cursor: text;
}
.value:hover {
  border-color: var(--rule-strong);
}
.income {
  color: var(--income);
}
.actions {
  display: flex;
  flex: none;
  gap: var(--space-4);
}
.actions :deep(.muted) {
  color: var(--muted);
}
.later {
  margin: var(--space-1) 0 var(--space-1);
  color: var(--muted);
  font-size: var(--text-sm);
}
.later.alone {
  margin: 0 0 var(--space-4);
}
.later a {
  color: var(--fg);
  text-decoration: none;
}
.later a:hover {
  text-decoration: underline;
}
/* Narrow: what and how much on one line, the buttons under them. */
@container (max-width: 640px) {
  .item {
    flex-wrap: wrap;
    gap: var(--space-1) var(--space-3);
  }
  .amount {
    width: 140px;
  }
  .actions {
    width: 100%;
    justify-content: flex-end;
  }
}
</style>
