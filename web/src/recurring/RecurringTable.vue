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
import { failedToSave } from "@/app/notice";
import UiTable, { type Column } from "@/ui/UiTable.vue";
import { deleteRecurring, unskipRecurring, updateRecurring } from "@/workspace/recurring";
import { store } from "@/workspace/store";
import { payableNow } from "./due";
import DuePay from "./DuePay.vue";
import RecurringDialog from "./RecurringDialog.vue";
import { parseSchedule } from "./schedule";
import { scheduleOptions, targetChanges, targetOptions, targetValue } from "./targets";

// The templates as a table, each edited in place in its row: the name, the
// category or where it goes, the account, the amount, how often. The next
// date says when it is due; a payment waiting is red and paid from there;
// the rest (the form, autopay, pause, delete) on a right click.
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

const columns: Column[] = [
  { key: "name", label: t("recurring.column.name"), main: true },
  { key: "target", label: t("column.target"), width: "minmax(0, 1.2fr)" },
  { key: "account", label: t("column.account"), width: "minmax(0, 0.8fr)" },
  { key: "schedule", label: t("recurring.column.schedule"), width: "130px" },
  { key: "next", label: t("recurring.column.next"), width: "150px" },
  { key: "amount", label: t("column.amount"), width: "140px", end: true, accent: true },
];

const menu = (item: Recurring) => [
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
  "separator" as const,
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
  <UiTable
    :columns="columns"
    :rows="items"
    :row-key="(item) => item.id"
    :menu="menu"
    :quiet="(item) => !!item.paused_at"
    plain
  >
    <template #cell-name="{ row: item }">
      <UiInlineText
        :value="item.description ?? ''"
        :placeholder="title(item)"
        clearable
        @save="(description) => save(item, { description: description || null })"
      />
    </template>
    <template #cell-target="{ row: item }">
      <UiInlineCombobox
        quiet
        :value="targetValue(item)"
        :options="targetOptions(item.account_id)"
        searchable
        :placeholder="t('transaction.no_category')"
        @save="(value) => save(item, targetChanges(value))"
      />
    </template>
    <template #cell-account="{ row: item }">
      <UiInlineCombobox
        quiet
        :value="item.account_id"
        :options="accountOptions"
        searchable
        @save="(account_id) => save(item, { account_id })"
      />
    </template>
    <template #cell-schedule="{ row: item }">
      <UiInlineCombobox
        quiet
        :value="`${item.unit}:${item.every}`"
        :options="scheduleOptions(`${item.unit}:${item.every}`)"
        @save="(value) => save(item, parseSchedule(value))"
      />
    </template>
    <template #cell-next="{ row: item }">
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
    </template>
    <template #cell-amount="{ row: item }">
      <span :class="{ income: item.type === 'income' }">
        <UiInlineText
          :value="item.amount ? moneyExact(item.amount, item.currency) : ''"
          :edit-value="plainAmount(item)"
          :placeholder="t('recurring.amount_varies')"
          clearable
          @save="(amount) => save(item, { amount: amount || null })"
        />
      </span>
    </template>
  </UiTable>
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
.income {
  color: var(--income);
}
.skipped {
  display: block;
  font-size: var(--text-sm);
}
.unskip {
  color: var(--fg);
}
</style>
