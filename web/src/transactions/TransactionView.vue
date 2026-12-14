<script setup lang="ts">
import {
  PhArrowDownLeft,
  PhArrowsLeftRight,
  PhArrowUpRight,
  PhClockCounterClockwise,
  PhFlag,
  PhHandshake,
  PhLink,
  PhPencilSimple,
  PhRepeat,
  PhScales,
  PhTrash,
} from "@phosphor-icons/vue";
import { computed, type Component } from "vue";
import type { Transaction } from "@/lib/api/types";
import { formatDate } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { failedToSave } from "@/app/notice";
import { repeat, repeatable } from "@/recurring/repeat";
import UiDatePicker from "@/ui/UiDatePicker.vue";
import UiDialog from "@/ui/UiDialog.vue";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import UiMoney from "@/ui/UiMoney.vue";
import { authorOf, store } from "@/workspace/store";
import { update } from "@/workspace/transactions";
import { categoryNames, kindLabel, title } from "./describe";
import { copyLink } from "./link";
import { categoryName } from "./options";
import type { Money, Row } from "./rows";
import { formEditable } from "./useCellEditing";

// An operation opened from the feed: what it is, large, the details in
// words, then what can be done with it, as a list's rows (changing it is one
// of them; the form opens then).
const props = defineProps<{ tx: Transaction; row: Row }>();
const emit = defineEmits<{ close: []; edit: []; remove: []; history: [] }>();

const icons: Record<Row["kind"], Component> = {
  expense: PhArrowUpRight,
  written_off: PhArrowUpRight,
  income: PhArrowDownLeft,
  forgiven_me: PhArrowDownLeft,
  transfer: PhArrowsLeftRight,
  exchange: PhArrowsLeftRight,
  gave: PhHandshake,
  got: PhHandshake,
  opening_debt: PhHandshake,
  opening_balance: PhFlag,
  adjustment: PhScales,
};

type Detail = { label: string; text?: string; money?: Money };

// The details as the row says them, each in its own words: where the money
// went from and to, what for or with whom, what more it carried.
const details = computed<Detail[]>(() => {
  const row = props.row;
  const out: Detail[] = [];
  if (row.description) out.push({ label: t("view.kind"), text: kindLabel(row) });
  const other = row.other;
  let from: string | null = null;
  let to: string | null = null;
  if (other.kind === "account") {
    [from, to] = other.arrow === "in" ? [other.name, row.account] : [row.account, other.name];
  } else if (row.tone === "income") to = row.account;
  else from = row.account;
  if (other.kind === "categories" && !row.lines.length)
    out.push({
      label: t("entry.category"),
      text: categoryNames(row) || t("transaction.no_category"),
    });
  if (other.kind === "person") out.push({ label: t("debt.who"), text: other.name });
  if (from) out.push({ label: t("entry.from_account"), text: from });
  if (to) out.push({ label: t("entry.to_account"), text: to });
  if (row.secondary) out.push({ label: t("entry.to_amount"), money: row.secondary });
  if (row.fee) out.push({ label: t("view.fee"), money: row.fee });
  const tags = row.tagIds
    .map((id) => store.tags.find((tag) => tag.id === id)?.name)
    .filter(Boolean)
    .join(", ");
  if (tags) out.push({ label: t("entry.tags"), text: tags });
  const author = authorOf(props.tx.created_by);
  if (author) out.push({ label: t("view.author"), text: author });
  return out;
});

// What the form does not change (an opening balance) still takes another
// day here; a reconciliation keeps the day its difference was found on.
const dateEditable = computed(() => !formEditable(props.tx) && props.tx.type !== "adjustment");

async function changeDate(date: string) {
  if (date !== props.tx.occurred_on)
    await update(props.tx, { occurred_on: date }).catch(failedToSave);
}

function repeatIt() {
  repeat(props.tx);
  emit("close");
}
</script>

<template>
  <UiDialog
    :open="true"
    :title="title(row)"
    hide-title
    narrow
    @update:open="(open: boolean) => !open && emit('close')"
  >
    <header class="head">
      <span class="mark"><component :is="icons[row.kind]" /></span>
      <p class="name">{{ title(row) }}</p>
      <UiDatePicker
        v-if="dateEditable"
        class="day"
        :model-value="row.date"
        @update:model-value="changeDate"
      />
      <p v-else class="day">{{ formatDate(row.date, locale) }}</p>
      <UiMoney
        class="figure"
        :class="row.tone"
        format="full"
        :value="row.money.amount"
        :currency="row.money.currency"
        :sign="row.signed ? 'always' : 'auto'"
      />
    </header>

    <section v-if="row.lines.length" class="block">
      <h3>{{ t("view.lines") }}</h3>
      <dl class="lines">
        <template v-for="(line, i) in row.lines" :key="i">
          <dt>{{ categoryName(line.categoryId) ?? t("transaction.no_category") }}</dt>
          <dd>
            <UiMoney format="full" :value="line.money.amount" :currency="line.money.currency" />
          </dd>
        </template>
      </dl>
    </section>

    <section v-if="details.length" class="block">
      <h3>{{ t("view.details") }}</h3>
      <dl class="pairs">
        <div v-for="d in details" :key="d.label" class="pair">
          <dt>{{ d.label }}</dt>
          <dd>
            <UiMoney
              v-if="d.money"
              format="full"
              :value="d.money.amount"
              :currency="d.money.currency"
            />
            <template v-else>{{ d.text }}</template>
          </dd>
        </div>
      </dl>
    </section>

    <UiList plain class="block actions">
      <UiListItem
        v-if="formEditable(tx)"
        button
        :icon="PhPencilSimple"
        :title="t('edit.open')"
        @click="emit('edit')"
      />
      <UiListItem
        v-if="repeatable(tx)"
        button
        :icon="PhRepeat"
        :title="t('recurring.repeat')"
        @click="repeatIt"
      />
      <UiListItem button :icon="PhLink" :title="t('transaction.copy_link')" @click="copyLink(tx)" />
      <UiListItem
        button
        :icon="PhClockCounterClockwise"
        :title="t('transaction.history')"
        @click="emit('history')"
      />
      <UiListItem button danger :icon="PhTrash" :title="t('edit.delete')" @click="emit('remove')" />
    </UiList>
  </UiDialog>
</template>

<style scoped>
/* What it is, centred: its kind's mark, its name and day, the amount large. */
.head {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--space-1);
  text-align: center;
}
.mark {
  display: grid;
  place-items: center;
  width: 56px;
  height: 56px;
  margin-bottom: var(--space-2);
  border-radius: 50%;
  background: var(--tile);
  color: var(--secondary);
}
.mark :deep(svg) {
  width: 26px;
  height: 26px;
}
.name {
  margin: 0;
  font-size: 1.125rem;
}
.day {
  margin: 0;
  color: var(--muted);
  font-size: var(--text-meta);
}
.figure {
  margin-top: var(--space-3);
  font-size: var(--text-figure);
  font-weight: 700;
  letter-spacing: var(--tracking-tight);
}
.figure.income {
  color: var(--income);
}
/* Each block apart by a faint line, its title as a section's. */
.block {
  margin-top: var(--space-4);
  padding-top: var(--space-4);
  border-top: 1px solid var(--rule-soft);
}
h3 {
  margin: 0 0 var(--space-4);
  font-size: var(--text-lg);
  font-weight: 500;
  letter-spacing: var(--tracking-tight);
}
/* Each detail as Yandex says it: the label, its value quietly under it. */
.pairs {
  display: flex;
  flex-direction: column;
  gap: var(--space-4);
  margin: 0;
}
.pair dt {
  margin: 0;
}
.pair dd {
  margin: 2px 0 0;
  color: var(--muted);
  font-size: var(--text-meta);
  overflow-wrap: anywhere;
}
/* The split's lines: category and its part on one line. */
.lines {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  gap: var(--space-4);
  margin: 0;
}
.lines dd {
  margin: 0;
}
.actions {
  padding-top: var(--space-3);
}
</style>
