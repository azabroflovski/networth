<script setup lang="ts">
import {
  PhCheck,
  PhLightning,
  PhPause,
  PhPencilSimple,
  PhPlay,
  PhTrash,
} from "@phosphor-icons/vue";
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from "reka-ui";
import { computed, ref } from "vue";
import type { Recurring } from "@/lib/api/types";
import { formatDay } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { moneyExact } from "@/lib/money/show";
import { accountOptions, categoryName } from "@/transactions/options";
import UiButton from "@/ui/UiButton.vue";
import { ask } from "@/ui/confirm";
import UiInlineCombobox from "@/ui/UiInlineCombobox.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import { failedToSave } from "@/app/notice";
import UiTableHead from "@/ui/UiTableHead.vue";
import UiTableRow from "@/ui/UiTableRow.vue";
import { deleteRecurring, unskipRecurring, updateRecurring } from "@/workspace/recurring";
import { store } from "@/workspace/store";
import { payableNow } from "./due";
import DuePay from "./DuePay.vue";
import RecurringDialog from "./RecurringDialog.vue";
import { parseSchedule } from "./schedule";
import { scheduleOptions, targetChanges, targetOptions, targetValue } from "./targets";

// The templates, each edited in place in its row: the name, the category or
// where it goes, the account, the amount, how often. The next date says
// when it is due; a payment waiting is red and paid from there, or from ⋯.
defineProps<{ items: Recurring[] }>();

const accountName = (id: string | null | undefined) =>
  store.accounts.find((a) => a.id === id)?.name ?? "";

function targetText(item: Recurring) {
  if (item.type === "transfer") return `→ ${accountName(item.to_account_id)}`;
  return categoryName(item.category_id ?? null) ?? "";
}

const title = (item: Recurring) => item.description ?? (targetText(item) || t(`type.${item.type}`));

// Due today or before and not marked yet: said in their rows.
// Payments waiting, by template: the oldest date, the only one payable.
const waiting = computed(() => new Map(payableNow().map((d) => [d.recurring.id, d])));
// The row whose paying card is open (from its date or its ⋯).
const paying = ref<string | null>(null);
// The one changed whole in the form, from its ⋯.
const editing = ref<Recurring | null>(null);

const save = (item: Recurring, changes: Parameters<typeof updateRecurring>[1]) =>
  updateRecurring(item, changes).catch(failedToSave);

const unskip = (item: Recurring) =>
  item.last_due_on && unskipRecurring(item, item.last_due_on).catch(failedToSave);

const menu = (item: Recurring): MenuItem[] => [
  { label: t("edit.open"), icon: PhPencilSimple, select: () => (editing.value = item) },
  ...(waiting.value.has(item.id)
    ? [
        { label: t("due.pay"), icon: PhCheck, select: () => (paying.value = item.id) },
        "separator" as const,
      ]
    : []),
  {
    label: t("recurring.auto_toggle"),
    icon: PhLightning,
    checked: item.auto,
    select: () => save(item, { auto: !item.auto }),
  },
  {
    label: item.paused_at ? t("recurring.resume") : t("recurring.pause"),
    icon: item.paused_at ? PhPlay : PhPause,
    select: () => save(item, { paused: !item.paused_at }),
  },
  "separator",
  { label: t("recurring.delete"), icon: PhTrash, danger: true, select: () => remove(item) },
];

async function remove(item: Recurring) {
  const sure = await ask({
    title: t("recurring.delete_title", { name: title(item) }),
    text: t("recurring.delete_text"),
    confirm: t("recurring.delete"),
    danger: true,
  });
  if (sure) await deleteRecurring(item).catch(failedToSave);
}

// "120000.00" edits as "120000", "9.90" as "9.9"; "1200" (no fraction) stays.
function plainAmount(item: Recurring) {
  const amount = item.amount ?? "";
  return amount.includes(".") ? amount.replace(/0+$/, "").replace(/\.$/, "") : amount;
}
</script>

<template>
  <div class="table">
    <UiTableHead class="head">
      <span>{{ t("recurring.column.name") }}</span>
      <span>{{ t("column.target") }}</span>
      <span>{{ t("column.account") }}</span>
      <span class="right">{{ t("column.amount") }}</span>
      <span>{{ t("recurring.column.schedule") }}</span>
      <span>{{ t("recurring.column.next") }}</span>
      <span />
    </UiTableHead>

    <UiTableRow
      v-for="item in items"
      :key="item.id"
      class="row"
      :class="{ paused: item.paused_at }"
    >
      <span class="cell name">
        <UiInlineText
          :value="item.description ?? ''"
          :placeholder="title(item)"
          clearable
          @save="(description) => save(item, { description: description || null })"
        />
      </span>
      <span class="cell target">
        <UiInlineCombobox
          quiet
          :value="targetValue(item)"
          :options="targetOptions(item.account_id)"
          searchable
          :placeholder="t('transaction.no_category')"
          @save="(value) => save(item, targetChanges(value))"
        />
      </span>
      <span class="cell account">
        <UiInlineCombobox
          quiet
          :value="item.account_id"
          :options="accountOptions"
          searchable
          @save="(account_id) => save(item, { account_id })"
        />
      </span>
      <span class="cell amount right" :class="{ income: item.type === 'income' }">
        <UiInlineText
          :value="item.amount ? moneyExact(item.amount, item.currency) : ''"
          :edit-value="plainAmount(item)"
          :placeholder="t('recurring.amount_varies')"
          clearable
          @save="(amount) => save(item, { amount: amount || null })"
        />
      </span>
      <span class="cell schedule">
        <UiInlineCombobox
          quiet
          :value="`${item.unit}:${item.every}`"
          :options="scheduleOptions(`${item.unit}:${item.every}`)"
          @save="(value) => save(item, parseSchedule(value))"
        />
      </span>
      <span class="cell next muted">
        <PopoverRoot
          v-if="waiting.has(item.id)"
          :open="paying === item.id"
          @update:open="(now: boolean) => (paying = now ? item.id : null)"
        >
          <PopoverTrigger class="late ui-action ui-quiet-line" v-tip="t('due.pay')">{{
            formatDay(item.next_due_on, locale)
          }}</PopoverTrigger>
          <PopoverPortal>
            <PopoverContent class="due-pop" side="bottom" align="start" :side-offset="6">
              <DuePay :due="waiting.get(item.id)!" @done="paying = null" />
            </PopoverContent>
          </PopoverPortal>
        </PopoverRoot>
        <template v-else>
          {{ item.paused_at ? t("recurring.paused") : formatDay(item.next_due_on, locale) }}
        </template>
        <template v-if="item.auto && !item.paused_at"> · {{ t("recurring.auto") }}</template>
        <span v-if="item.last_skipped && item.last_due_on" class="skipped">
          {{ t("recurring.skipped", { date: formatDay(item.last_due_on, locale) }) }} ·
          <UiButton variant="link" class="unskip" @click="unskip(item)">{{
            t("recurring.unskip")
          }}</UiButton>
        </span>
      </span>
      <span class="cell actions ui-row-actions">
        <UiMenu :items="menu(item)" align="end" trigger="dots" :aria-label="t('row.actions')" />
      </span>
    </UiTableRow>
  </div>
  <RecurringDialog
    :open="editing !== null"
    :recurring="editing"
    @update:open="(now: boolean) => !now && (editing = null)"
  />
</template>

<style scoped>
/* A date that waits: red, and a way to pay it. */
.late {
  padding: 0;
  border: 0;
  background: none;
  color: var(--danger);
  font: inherit;
  cursor: pointer;
}
.table {
  --cols: minmax(0, 1fr) minmax(0, 1.3fr) minmax(0, 0.8fr) 130px 120px 150px 28px;
}
.cell {
  min-width: 0;
}
.right {
  text-align: right;
}
.muted {
  color: var(--muted);
}
.income {
  color: var(--income);
}
.paused > .cell:not(.actions) {
  opacity: 0.5;
}
.skipped {
  display: block;
  font-size: var(--text-sm);
}
.unskip {
  color: var(--fg);
}
/* Narrow: a payment in three short lines, what and how much first. */
@container (max-width: 880px) {
  .head {
    display: none;
  }
  .row {
    grid-template-columns: minmax(0, 1fr) minmax(0, 1fr) 28px;
    grid-template-areas:
      "name amount actions"
      "target schedule actions"
      "account next actions";
    gap: 0 var(--space-3);
    padding-block: var(--space-2);
  }
  .name {
    grid-area: name;
  }
  .amount {
    grid-area: amount;
  }
  .target {
    grid-area: target;
  }
  .schedule {
    grid-area: schedule;
    text-align: right;
  }
  .account {
    grid-area: account;
  }
  .next {
    grid-area: next;
    text-align: right;
  }
  .actions {
    grid-area: actions;
  }
  .target,
  .schedule,
  .account,
  .next {
    color: var(--muted);
    font-size: var(--text-sm);
  }
}
</style>
