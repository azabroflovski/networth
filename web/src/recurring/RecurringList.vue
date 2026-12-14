<script setup lang="ts">
import {
  PhArrowCounterClockwise,
  PhLightning,
  PhPause,
  PhPlay,
  PhTrash,
} from "@phosphor-icons/vue";
import { computed, ref } from "vue";
import type { Recurring } from "@/lib/api/types";
import { formatDay } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { failedToSave } from "@/app/notice";
import { ask } from "@/ui/confirm";
import UiCollapsible from "@/ui/UiCollapsible.vue";
import UiContextMenu from "@/ui/UiContextMenu.vue";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiSection from "@/ui/UiSection.vue";
import { deleteRecurring, unskipRecurring, updateRecurring } from "@/workspace/recurring";
import { store } from "@/workspace/store";
import RecurringDialog from "./RecurringDialog.vue";
import { recurringTitle, scheduleLabel } from "./targets";

// The templates on cards by kind (spent, received, moved to an account),
// each by its next date; the paused under a toggle. A row: the name, under
// it how often, when next and from which account; the amount on the right.
// A click opens the form; a right click the rest (autopay, pause, delete).
const props = defineProps<{ items: Recurring[] }>();

const KINDS = ["expense", "income", "transfer"] as const;
const byNext = (a: Recurring, b: Recurring) => a.next_due_on.localeCompare(b.next_due_on);
const groups = computed(() =>
  KINDS.map((kind) => ({
    kind,
    items: props.items.filter((r) => r.type === kind && !r.paused_at).toSorted(byNext),
  })).filter((g) => g.items.length),
);
const paused = computed(() => props.items.filter((r) => r.paused_at));

const accountName = (id: string | null | undefined) =>
  store.accounts.find((a) => a.id === id)?.name ?? "";

function metaOf(item: Recurring) {
  const parts = [scheduleLabel(item.unit, item.every)];
  if (item.paused_at) parts.unshift(t("recurring.paused"));
  else parts.push(formatDay(item.next_due_on, locale.value));
  parts.push(
    item.type === "transfer"
      ? `${accountName(item.account_id)} → ${accountName(item.to_account_id)}`
      : accountName(item.account_id),
  );
  if (item.auto && !item.paused_at) parts.push(t("recurring.auto"));
  if (item.last_skipped && item.last_due_on)
    parts.push(t("recurring.skipped", { date: formatDay(item.last_due_on, locale.value) }));
  return parts.filter(Boolean).join(" · ");
}

const editing = ref<Recurring | null>(null);

const save = (item: Recurring, changes: Parameters<typeof updateRecurring>[1]) =>
  updateRecurring(item, changes).catch(failedToSave);

const menu = (item: Recurring) => [
  {
    label: t("recurring.auto_toggle"),
    icon: PhLightning,
    checked: item.auto,
    select: () => save(item, { auto: !item.auto }),
  },
  ...(item.last_skipped && item.last_due_on
    ? [
        {
          label: t("recurring.unskip_one", { date: formatDay(item.last_due_on, locale.value) }),
          icon: PhArrowCounterClockwise,
          select: () => unskipRecurring(item, item.last_due_on!).catch(failedToSave),
        },
      ]
    : []),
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
    title: t("recurring.delete_title", { name: recurringTitle(item) }),
    text: t("recurring.delete_text"),
    confirm: t("recurring.delete"),
    danger: true,
  });
  if (sure) await deleteRecurring(item).catch(failedToSave);
}
</script>

<template>
  <UiSection v-for="g in groups" :key="g.kind" :title="t(`recurring.section.${g.kind}`)">
    <UiList>
      <UiContextMenu v-for="item in g.items" :key="item.id" :items="menu(item)">
        <UiListItem
          button
          :title="recurringTitle(item)"
          :meta="metaOf(item)"
          @click="editing = item"
        >
          <UiMoney
            v-if="item.amount"
            format="full"
            :class="{ income: item.type === 'income' }"
            :value="item.amount"
            :currency="item.currency"
            code
          />
          <span v-else class="varies">{{ t("recurring.amount_varies") }}</span>
        </UiListItem>
      </UiContextMenu>
    </UiList>
  </UiSection>

  <UiCollapsible
    v-if="paused.length"
    class="paused"
    :label="t('recurring.paused_count', { count: paused.length })"
  >
    <UiList>
      <UiContextMenu v-for="item in paused" :key="item.id" :items="menu(item)">
        <UiListItem
          button
          quiet
          :title="recurringTitle(item)"
          :meta="metaOf(item)"
          @click="editing = item"
        >
          <UiMoney
            v-if="item.amount"
            format="full"
            :value="item.amount"
            :currency="item.currency"
            code
          />
        </UiListItem>
      </UiContextMenu>
    </UiList>
  </UiCollapsible>

  <RecurringDialog
    :open="editing !== null"
    :recurring="editing"
    @update:open="(now: boolean) => !now && (editing = null)"
  />
</template>

<style scoped>
.income {
  color: var(--income);
}
.varies {
  color: var(--muted);
}
.paused {
  margin-top: var(--space-5);
}
</style>
