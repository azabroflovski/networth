<script setup lang="ts">
import {
  PhCalendarBlank,
  PhClockCounterClockwise,
  PhLink,
  PhPencilSimple,
  PhRepeat,
  PhTrash,
} from "@phosphor-icons/vue";
import { computed, ref } from "vue";
import type { Transaction } from "@/lib/api/types";
import { formatDay } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { exponentOf } from "@/lib/money";
import { moneyExact } from "@/lib/money/show";
import { mainCurrency } from "@/rates/choice";
import { repeat, repeatable } from "@/recurring/repeat";
import { failedToSave } from "@/app/notice";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiDatePicker from "@/ui/UiDatePicker.vue";
import UiInlineCombobox from "@/ui/UiInlineCombobox.vue";
import UiContextMenu from "@/ui/UiContextMenu.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiTableRow from "@/ui/UiTableRow.vue";
import UiTagPicker from "@/ui/UiTagPicker.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import { authorOf, store } from "@/workspace/store";
import { update } from "@/workspace/transactions";
import { otherText, title } from "./describe";
import { copyLink } from "./link";
import { categoryName } from "./options";
import type { Row } from "./rows";
import { newTag } from "./targets";
import {
  type CellEditing,
  cellOptions,
  cellValue,
  editable,
  formEditable,
  takesNoCategory,
} from "./useCellEditing";

// One operation in the list, its cells edited in place (`cells`, shared by
// the list: one cell at a time); the rest (the form, history, delete) in the
// menu a right click or a long press opens on it. `accountId`: shown on an account's page,
// with the balance after it; `byAmount`: the list is sorted by amount, so
// the row says its own date.
const props = defineProps<{
  tx: Transaction;
  row: Row;
  cells: CellEditing;
  balanceAfter: string | null;
  accountId?: string;
  byAmount?: boolean;
}>();
const emit = defineEmits<{ remove: []; history: [] }>();

// What the form does not edit (an opening balance) changes its date from the
// menu: the calendar opens by the row. A reconciliation keeps its date: the
// difference was found on that day.
const pickingDate = ref(false);

const menu = computed<InstanceType<typeof UiContextMenu>["$props"]["items"]>(() => {
  const tx = props.tx;
  return [
    ...(formEditable(tx)
      ? [{ label: t("edit.open"), icon: PhPencilSimple, select: () => props.cells.openForm(tx) }]
      : tx.type === "adjustment"
        ? []
        : [
            {
              label: t("edit.date"),
              icon: PhCalendarBlank,
              select: () => (pickingDate.value = true),
            },
          ]),
    ...(repeatable(tx)
      ? [{ label: t("recurring.repeat"), icon: PhRepeat, select: () => repeat(tx) }]
      : []),
    {
      label: t("transaction.history"),
      icon: PhClockCounterClockwise,
      select: () => emit("history"),
    },
    { label: t("transaction.copy_link"), icon: PhLink, select: () => copyLink(tx) },
    "separator",
    { label: t("edit.delete"), icon: PhTrash, danger: true, select: () => emit("remove") },
  ];
});

// The amount says its currency only where it is not the obvious one: not on
// an account's page, not the main one. Its field says it the same, so the
// number stays where it was as it opens.
const showsCode = computed(
  () => !props.accountId && props.row.money.currency !== mainCurrency.value,
);

// The sign the figure shows stays before the number while it is typed (the
// typed amount has none). An opening balance is typed with its own sign.
const amountSign = computed(() => {
  if (props.tx.type === "opening_balance") return undefined;
  if (props.row.money.amount.startsWith("-")) return "−";
  return props.row.signed ? "+" : undefined;
});

const sameSet = (a: string[], b: string[]) =>
  a.length === b.length && a.every((id) => b.includes(id));

async function saveTags(ids: string[]) {
  if (sameSet(ids, props.tx.tag_ids ?? [])) return;
  await update(props.tx, { tag_ids: ids }).catch(failedToSave);
}

async function saveDescription(value: string) {
  await update(props.tx, { description: value || null }).catch(failedToSave);
}

async function changeDate(date: string) {
  if (date !== props.tx.occurred_on)
    await update(props.tx, { occurred_on: date }).catch(failedToSave);
}
</script>

<template>
  <UiContextMenu :items="menu">
    <UiTableRow
      class="row"
      :class="{
        opening: row.type === 'opening_balance',
        move: row.other.kind === 'account' && row.other.arrow === 'move',
        fresh: store.fresh.includes(tx.id),
      }"
      :data-id="tx.id"
    >
      <!-- The date of what the form edits is in the form; of the rest, the
         calendar is opened from the menu, here by the row. -->
      <UiDatePicker
        v-if="!formEditable(tx) && tx.type !== 'adjustment'"
        class="row-date"
        icon
        tabindex="-1"
        :model-value="row.date"
        :open="pickingDate"
        @update:open="(o: boolean) => (pickingDate = o)"
        @update:model-value="changeDate"
      />

      <span class="cell with-day">
        <UiInlineText
          :value="tx.description ?? ''"
          :placeholder="title(row)"
          :label="t('transaction.description')"
          clearable
          @save="saveDescription"
        />
        <span v-if="authorOf(tx.created_by)" class="row-day">{{ authorOf(tx.created_by) }}</span>
        <span v-if="byAmount" class="row-day">{{ formatDay(row.date, locale) }}</span>
      </span>

      <span class="cell with-tags" :class="{ locked: !formEditable(tx) }">
        <UiInlineCombobox
          quiet
          class="muted"
          searchable
          :editing="cells.isEditing(tx.id, 'other')"
          :value="cellValue(tx, 'other')"
          :options="cellOptions(tx, 'other')"
          :none="takesNoCategory(tx) ? t('transaction.no_category') : undefined"
          :disabled="!formEditable(tx)"
          @update:editing="(on: boolean) => (on ? cells.edit(tx, 'other') : cells.cancel())"
          @save="(v: string) => cells.pickCell(tx, 'other', v)"
          @clear="cells.pickCell(tx, 'other', null)"
        >
          {{ otherText(row) }}
        </UiInlineCombobox>
        <UiTagPicker
          :model-value="tx.tag_ids ?? []"
          :tags="store.tags"
          :create="newTag"
          :add="t('tags.add_one')"
          class="row-tags"
          @close="saveTags"
        />
      </span>

      <span v-if="!accountId" class="cell account-cell" :class="{ locked: !formEditable(tx) }">
        <UiInlineCombobox
          quiet
          class="muted"
          searchable
          :editing="cells.isEditing(tx.id, 'account')"
          :value="cellValue(tx, 'account')"
          :options="cellOptions(tx, 'account')"
          :disabled="!formEditable(tx)"
          @update:editing="(on: boolean) => (on ? cells.edit(tx, 'account') : cells.cancel())"
          @save="(v: string) => cells.pickCell(tx, 'account', v)"
          >{{ row.account }}</UiInlineCombobox
        >
      </span>

      <span
        class="cell amount-cell"
        :class="{
          editing: cells.isEditing(tx.id, 'amount'),
          locked: !editable(tx) && !formEditable(tx),
        }"
        @click="cells.edit(tx, 'amount')"
      >
        <UiAmountField
          inline
          v-if="cells.isEditing(tx.id, 'amount') && cells.cellDraft.value"
          v-model="cells.cellDraft.value.amount"
          :exponent="exponentOf(row.money.currency)"
          :currency="row.money.currency"
          :code="showsCode"
          :prefix="amountSign"
          @keydown="cells.onCellKey"
          @blur="cells.onCellBlur(tx.id, 'amount')"
        />
        <span
          v-else
          class="money-cell"
          :class="row.tone"
          v-tip="
            balanceAfter !== null
              ? t('list.balance_after', { amount: moneyExact(balanceAfter, row.money.currency) })
              : undefined
          "
        >
          <UiMoney
            format="full"
            :value="row.money.amount"
            :currency="row.money.currency"
            :sign="row.signed ? 'always' : 'auto'"
            :code="showsCode"
          />
          <UiMoney
            format="full"
            v-if="row.secondary"
            class="secondary"
            :value="row.secondary.amount"
            :currency="row.secondary.currency"
          />
          <span v-if="row.fee" class="fee">
            {{ t("list.fee") }}
            <UiMoney format="full" :value="row.fee.amount" :currency="row.fee.currency" />
          </span>
        </span>
      </span>

      <div v-for="(line, i) in row.lines" :key="i" class="line">
        <span>{{ categoryName(line.categoryId) ?? t("transaction.no_category") }}</span>
        <UiMoney
          format="full"
          :value="line.money.amount"
          :currency="line.money.currency"
          :code="false"
        />
      </div>
    </UiTableRow>
  </UiContextMenu>
</template>

<style scoped>
/* The row is lit under the pointer; a value in it is not, only the one being
   typed in gets a fill, a step darker than the row. */
.ui-table-row.row {
  --inline-hover: transparent;
  --inline-edit: var(--hover);
  --inline-min-w: 1ch;
}
/* While typed, the figure keeps its weight. */
.amount-cell.editing {
  font-weight: 500;
}
/* Sorted by amount, each row says its own date. */
.row-day {
  flex: none;
  margin-left: var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
}
/* Only the anchor of the calendar: unseen, not clicked. */
.row-date {
  position: absolute;
  top: 0;
  left: var(--space-2);
  width: 1px;
  height: 100%;
  opacity: 0;
  pointer-events: none;
}
/* How an account or a debt began is not an event of the month: quieter. */
.row.opening .with-day .text {
  color: var(--muted);
}
/* Just written or changed: marked until the next one, or a moment. */
.row.fresh {
  background: var(--fresh);
}
.cell {
  min-width: 0;
  padding: var(--space-1) 0;
}
/* The hover fill hugs the value, not the whole column, like the parts
   of a draft in the home page's field. */
.text {
  display: inline-block;
  max-width: calc(100% + 2 * var(--inline-pad-x));
  vertical-align: top;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  padding: var(--inline-pad-y) var(--inline-pad-x);
  margin: calc(-1 * var(--inline-pad-y)) calc(-1 * var(--inline-pad-x));
  border: 1px solid transparent;
  border-radius: var(--radius);
  cursor: text;
}
.cell:not(.locked) .text:hover,
.cell:not(.locked) .money-cell:hover {
  background: var(--inline-hover);
  box-shadow: var(--inline-hover-frame);
}
.with-tags {
  display: flex;
  align-items: center;
  gap: var(--space-1);
}
.with-tags > :first-child {
  flex: 1;
  min-width: 0;
}
.with-tags > .ui-inline-choice {
  flex: 0 1 auto;
}
.row-tags {
  flex: none;
  max-width: 50%;
}
/* No tags yet: the way to add one waits at the far edge, clear of the name. */
.row-tags.empty {
  margin-left: auto;
}
/* With tags, they go under the category as a second, smaller line, not
   beside it: "Кафе и рестораны" over "#Друзья". */
.with-tags:has(.row-tags:not(.empty)) {
  flex-direction: column;
  align-items: flex-start;
  gap: 0;
  padding-block: var(--space-2);
}
.with-tags:has(.row-tags:not(.empty)) .row-tags {
  max-width: 100%;
  margin-left: calc(-1 * var(--space-1));
  font-size: var(--text-sm);
}
/* A flex box, so the value inside sits on the row's baseline like the rest. */
.account-cell {
  display: flex;
}
.with-day {
  display: flex;
  align-items: center;
  gap: var(--space-1);
}
.with-day > .text {
  min-width: 0;
}
.row .row-tags.empty {
  opacity: 0;
}
.row:hover .row-tags.empty,
.row-tags:has([data-state="open"]) {
  opacity: 1;
}
.locked .text {
  cursor: default;
}
.muted {
  color: var(--secondary);
}
.date {
  font-size: var(--text-sm);
}
.right,
.amount-cell {
  text-align: right;
}
.amount-cell {
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  gap: var(--space-1);
}
.money-cell {
  display: flex;
  flex-direction: column;
  align-self: flex-end;
  align-items: flex-end;
  padding: var(--inline-pad-y) var(--inline-pad-x);
  margin: calc(-1 * var(--inline-pad-y)) calc(-1 * var(--inline-pad-x));
  border: 1px solid transparent;
  border-radius: var(--radius);
  font-weight: 500;
  cursor: text;
}
.locked .money-cell {
  cursor: default;
}
.money-cell.income {
  color: var(--income);
}
.money-cell.neutral {
  color: var(--muted);
  font-weight: 400;
}
.secondary,
.fee {
  font-size: var(--text-sm);
  font-weight: 400;
}
.fee {
  color: var(--muted);
}
.line {
  grid-column: 1 / -1;
  display: flex;
  justify-content: space-between;
  padding: 0 0 var(--space-1) var(--space-3);
  color: var(--muted);
  font-size: var(--text-sm);
}
/* In a column (the operations page) or a narrow window: a row in two lines,
   what and how much above; below, quieter, one line of the rest joined by
   dots ("Топливо · Карта", "Карта → Вклад"), the tags at its end, where
   one is added on hover. On the right only the figure. */
@container (max-width: 720px) {
  .row {
    position: relative;
    grid-template-columns: minmax(0, max-content) minmax(0, max-content) minmax(0, 1fr) auto;
    grid-template-areas:
      "what what what amount"
      "other side tags tags";
    column-gap: 0;
    align-items: start;
    padding-block: var(--space-2);
    font-size: var(--text-lg);
  }
  .row.move {
    grid-template-areas:
      "what what what amount"
      "side other tags tags";
  }
  .row > .cell {
    padding: 0;
  }
  .row > .with-day {
    grid-area: what;
  }
  .row > .amount-cell {
    grid-area: amount;
    padding-left: var(--space-3);
  }
  /* The category and the tags take their own places in the line. */
  .row > .with-tags {
    display: contents;
  }
  .with-tags > .ui-inline-choice {
    grid-area: other;
  }
  /* The line's parts sit on one baseline, whatever their own padding. */
  .with-tags > *,
  .row > .account-cell {
    align-self: baseline;
  }
  .with-tags > .row-tags,
  .with-tags:has(.row-tags:not(.empty)) .row-tags {
    grid-area: tags;
    justify-self: start;
    margin-left: var(--space-1);
    font-size: inherit;
  }
  .row-tags :deep(.tag-trigger) {
    font-size: inherit;
  }
  .row > .account-cell {
    grid-area: side;
    gap: var(--space-1);
    padding-left: var(--space-1);
  }
  .row > .account-cell::before {
    content: "·";
  }
  .row.move > .account-cell {
    padding: 0 var(--space-1) 0 0;
  }
  .row.move > .account-cell::before,
  .row:has(> .with-tags > .ui-inline-choice.empty) > .account-cell::before {
    content: none;
  }
  .row:has(> .with-tags > .ui-inline-choice.empty) > .account-cell {
    padding-left: 0;
  }
  .row > .with-tags,
  .row > .account-cell {
    color: var(--muted);
    font-size: var(--text);
  }
  .row > .with-tags :deep(.muted),
  .row > .account-cell :deep(.muted) {
    color: inherit;
  }
  .line {
    grid-column: 1 / -1;
    padding: var(--space-1) 0 0 var(--space-3);
    font-size: var(--text);
  }
}
</style>
