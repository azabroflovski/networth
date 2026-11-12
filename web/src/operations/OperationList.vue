<script setup lang="ts">
import { computed, nextTick, ref } from "vue";
import type { Transaction } from "@/api/types";
import { formatDay, localDate, shiftDays } from "@/dates";
import { locale, t } from "@/i18n";
import { sumDecimals } from "@/money";
import { correct, exponentOf, reverse, store, updateDescription } from "@/sample";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiTextField from "@/ui/UiTextField.vue";
import { accountOptions, categoryName, categoryOptions } from "./options";
import { type Row, sides, toRow } from "./rows";

const props = defineProps<{ transactions: Transaction[]; accountId?: string }>();

const days = computed(() => {
  const sorted = props.transactions.toSorted(
    (a, b) =>
      b.occurred_on.localeCompare(a.occurred_on) || b.inserted_at.localeCompare(a.inserted_at),
  );
  const groups = new Map<string, Row[]>();
  for (const tx of sorted) {
    const row = toRow(tx, props.accountId);
    groups.set(row.date, [...(groups.get(row.date) ?? []), row]);
  }
  return [...groups].map(([date, rows]) => ({ date, rows, spent: spent(rows) }));
});

function spent(rows: Row[]) {
  const byCurrency = new Map<string, string[]>();
  for (const row of rows) {
    if (row.tone !== "expense") continue;
    const amounts = byCurrency.get(row.money.currency) ?? [];
    byCurrency.set(row.money.currency, [...amounts, row.money.amount]);
  }
  return [...byCurrency].map(([currency, amounts]) => ({ currency, amount: sumDecimals(amounts) }));
}

function dayLabel(date: string) {
  const text = formatDay(date, locale.value);
  const today = localDate();
  if (date === today) return t("date.today", { date: text });
  if (date === shiftDays(today, -1)) return t("date.yesterday", { date: text });
  return text;
}

function title(row: Row) {
  return row.description ?? categoryName(row.categoryIds[0] ?? null) ?? t(`type.${row.type}`);
}

function subtitle(row: Row) {
  if (row.type === "transfer" || row.type === "exchange") return t(`type.${row.type}`);
  const names = row.categoryIds.map(categoryName).filter(Boolean);
  if (names.length) return names.join(", ");
  return row.type === "expense" || row.type === "income"
    ? t("operation.no_category")
    : t(`type.${row.type}`);
}

const tagNames = (ids: string[]) =>
  ids.map((id) => store.tags.find((tag) => tag.id === id)?.name).filter(Boolean);

type Draft = {
  description: string;
  category: string | null;
  account: string | null;
  toAccount: string | null;
  amount: string | null;
};
const editing = ref<string | null>(null);
const confirmDelete = ref(false);
const draft = ref<Draft>({
  description: "",
  category: null,
  account: null,
  toAccount: null,
  amount: null,
});
const original = ref<Draft>({ ...draft.value });
const editor = ref<HTMLElement[]>([]);

const editingTx = computed(() => props.transactions.find((tx) => tx.id === editing.value));
const editingRow = computed(() => (editingTx.value ? toRow(editingTx.value) : null));
const editKind = computed(() => {
  const row = editingRow.value;
  if (!row) return "description";
  if ((row.type === "expense" || row.type === "income") && row.lines.length === 0) return "line";
  if (row.type === "transfer") return "transfer";
  return "description";
});
const editCurrency = computed(
  () => store.accounts.find((a) => a.id === draft.value.account)?.currency,
);

async function startEdit(tx: Transaction) {
  const row = toRow(tx);
  const user = sides(tx.entries);
  const from = user.find((side) => side.money.amount.startsWith("-"));
  const to = user.find((side) => !side.money.amount.startsWith("-"));
  const own = user[0];
  const values: Draft =
    tx.type === "transfer"
      ? {
          description: tx.description ?? "",
          category: null,
          account: from?.accountId ?? null,
          toAccount: to?.accountId ?? null,
          amount: to?.money.amount ?? null,
        }
      : {
          description: tx.description ?? "",
          category: row.categoryIds[0] ?? null,
          account: own?.accountId ?? null,
          toAccount: null,
          amount: own ? own.money.amount.replace("-", "") : null,
        };
  draft.value = { ...values };
  original.value = { ...values };
  confirmDelete.value = false;
  editing.value = tx.id;
  await nextTick();
  editor.value[0]?.querySelector("input")?.focus();
}

function cancel() {
  editing.value = null;
}

function save() {
  const tx = editingTx.value;
  if (!tx) return;
  const d = draft.value;
  const o = original.value;
  const description = d.description.trim() || null;
  const moneyChanged =
    d.category !== o.category ||
    d.account !== o.account ||
    d.toAccount !== o.toAccount ||
    d.amount !== o.amount;

  if (!moneyChanged || editKind.value === "description") {
    if (description !== tx.description) updateDescription(tx.id, description);
  } else if (!d.amount || !d.account) {
    return;
  } else if (editKind.value === "transfer") {
    if (!d.toAccount) return;
    correct(tx.id, {
      type: "transfer",
      from_account_id: d.account,
      to_account_id: d.toAccount,
      amount: d.amount,
      description,
      tag_ids: tx.tag_ids,
    });
  } else {
    correct(tx.id, {
      type: tx.type as "expense" | "income",
      account_id: d.account,
      lines: [{ amount: d.amount, category_id: d.category }],
      description,
      tag_ids: tx.tag_ids,
    });
  }
  editing.value = null;
}

function remove() {
  if (!confirmDelete.value) {
    confirmDelete.value = true;
    return;
  }
  if (editing.value) reverse(editing.value);
  editing.value = null;
}

function onEditorKey(event: KeyboardEvent) {
  if (event.key === "Escape") cancel();
  if (
    event.key === "Enter" &&
    !event.defaultPrevented &&
    !(event.target instanceof HTMLButtonElement)
  ) {
    event.preventDefault();
    save();
  }
}

const txById = (id: string) => props.transactions.find((tx) => tx.id === id);
</script>

<template>
  <p v-if="days.length === 0" class="empty">{{ t("list.empty") }}</p>
  <section v-for="day in days" :key="day.date" class="day">
    <header class="day-head">
      <span>{{ dayLabel(day.date) }}</span>
      <span class="day-spent">
        <UiMoney
          v-for="s in day.spent"
          :key="s.currency"
          :value="s.amount"
          :currency="s.currency"
          :exponent="exponentOf(s.currency)"
          :hide-code="day.spent.length === 1"
        />
      </span>
    </header>

    <template v-for="row in day.rows" :key="row.id">
      <div v-if="editing === row.id" ref="editor" class="edit" @keydown="onEditorKey">
        <div class="edit-fields">
          <UiTextField v-model="draft.description" :placeholder="t('entry.description')" />
          <template v-if="editKind === 'line'">
            <UiCombobox
              v-model="draft.category"
              :options="categoryOptions(row.type === 'income' ? 'income' : 'expense')"
              :placeholder="t('entry.category')"
            />
            <UiCombobox v-model="draft.account" :options="accountOptions" />
          </template>
          <template v-else-if="editKind === 'transfer'">
            <UiCombobox v-model="draft.account" :options="accountOptions" />
            <UiCombobox v-model="draft.toAccount" :options="accountOptions" />
          </template>
          <template v-if="editKind !== 'description'">
            <UiAmountField
              v-model="draft.amount"
              :exponent="editCurrency ? exponentOf(editCurrency) : 2"
              :currency="editCurrency"
              :invalid="!draft.amount"
            />
          </template>
        </div>
        <div class="edit-actions">
          <UiButton variant="danger" class="delete" @click="remove">
            {{ confirmDelete ? t("edit.delete_confirm") : t("edit.delete") }}
          </UiButton>
          <span v-if="editKind !== 'description'" class="hint">{{ t("edit.new_version") }}</span>
          <UiButton @click="cancel">{{ t("edit.cancel") }} <kbd>Esc</kbd></UiButton>
          <UiButton variant="primary" @click="save">{{ t("edit.save") }} <kbd>Enter</kbd></UiButton>
        </div>
      </div>

      <template v-else>
        <div
          class="op"
          tabindex="0"
          @click="startEdit(txById(row.id)!)"
          @keydown.enter="startEdit(txById(row.id)!)"
        >
          <span class="desc">
            <span class="title">
              {{ title(row) }}
              <span v-if="row.corrected" class="badge">{{ t("operation.corrected") }}</span>
            </span>
            <span class="sub">{{ subtitle(row) }}</span>
          </span>
          <span class="accounts">{{ row.accounts.join(" → ") }}</span>
          <span class="tags">
            <span v-for="name in tagNames(row.tagIds)" :key="name">{{ name }}</span>
          </span>
          <span class="amount" :class="row.tone">
            <UiMoney
              :value="row.money.amount"
              :currency="row.money.currency"
              :exponent="exponentOf(row.money.currency)"
              :signed="row.signed"
            />
            <UiMoney
              v-if="row.secondary"
              class="secondary"
              :value="row.secondary.amount"
              :currency="row.secondary.currency"
              :exponent="exponentOf(row.secondary.currency)"
            />
          </span>
        </div>
        <div v-for="(line, i) in row.lines" :key="i" class="line">
          <span>{{ categoryName(line.categoryId) ?? t("operation.no_category") }}</span>
          <UiMoney
            :value="line.money.amount"
            :currency="line.money.currency"
            :exponent="exponentOf(line.money.currency)"
            hide-code
          />
        </div>
      </template>
    </template>
  </section>
</template>

<style scoped>
.empty {
  margin: var(--space-6) 0;
  color: var(--muted);
}
.day {
  margin-top: var(--space-5);
}
.day-head {
  display: flex;
  justify-content: space-between;
  padding: 0 var(--space-2) var(--space-2);
  border-bottom: 1px solid var(--rule-strong);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 500;
}
.day-spent {
  display: flex;
  gap: var(--space-3);
}
.op {
  display: grid;
  grid-template-columns: minmax(0, 1.5fr) minmax(0, 1fr) minmax(0, 0.7fr) 180px;
  align-items: center;
  gap: var(--space-3);
  min-height: var(--row-h);
  padding: var(--space-1) var(--space-2);
  border-bottom: 1px solid var(--rule);
  cursor: pointer;
}
.op:hover {
  background: var(--hover);
}
.desc {
  display: flex;
  flex-direction: column;
  min-width: 0;
}
.title,
.sub,
.accounts {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.sub,
.accounts,
.tags,
.badge {
  color: var(--muted);
}
.sub,
.tags,
.badge {
  font-size: var(--text-sm);
}
.badge {
  margin-left: var(--space-2);
}
.tags {
  display: flex;
  gap: var(--space-2);
  overflow: hidden;
}
.amount {
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  font-weight: 500;
}
.amount.income {
  color: var(--income);
}
.amount.neutral {
  color: var(--muted);
  font-weight: 400;
}
.secondary {
  font-size: var(--text-sm);
  font-weight: 400;
}
.line {
  display: flex;
  justify-content: space-between;
  padding: 2px var(--space-2) 2px var(--space-5);
  border-bottom: 1px solid var(--rule);
  color: var(--muted);
  font-size: var(--text-sm);
}
.edit {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
  padding: var(--space-2) 0;
  border-bottom: 1px solid var(--rule);
}
.edit-fields {
  display: grid;
  grid-template-columns: minmax(0, 1.5fr) minmax(0, 1fr) minmax(0, 1fr) 150px;
  gap: var(--space-2);
}
.edit-actions {
  display: flex;
  align-items: center;
  gap: var(--space-2);
}
.edit-actions .delete {
  margin-right: auto;
}
.edit-actions .hint {
  color: var(--muted);
  font-size: var(--text-sm);
}
</style>
