<script setup lang="ts">
import { PhLightning, PhPause, PhPlay, PhTrash } from "@phosphor-icons/vue";
import { computed, ref } from "vue";
import { useRoute, useRouter } from "vue-router";
import type { Recurring } from "@/api/types";
import { ask } from "@/confirm";
import { mostAccountsFirst } from "@/currencyChoice";
import { deleteRecurring, exponentOf, store, unskipRecurring, updateRecurring } from "@/data";
import { formatDay, localDate } from "@/dates";
import { locale, t } from "@/i18n";
import { formatAmount, toDecimal, toMinor } from "@/money";
import { failedToSave } from "@/notice";
import { accountOptions, categoryName } from "@/operations/options";
import NewRecurringDialog from "@/recurring/NewRecurringDialog.vue";
import { costs, parseSchedule } from "@/recurring/schedule";
import { scheduleOptions, targetChanges, targetOptions, targetValue } from "@/recurring/targets";
import UiAddButton from "@/ui/UiAddButton.vue";
import UiButton from "@/ui/UiButton.vue";
import UiEmpty from "@/ui/UiEmpty.vue";
import UiInlineCombobox from "@/ui/UiInlineCombobox.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import UiLead from "@/ui/UiLead.vue";
import UiLink from "@/ui/UiLink.vue";
import UiNote from "@/ui/UiNote.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";

const accountName = (id: string | null | undefined) =>
  store.accounts.find((a) => a.id === id)?.name ?? "";

function targetText(item: Recurring) {
  if (item.type === "transfer") return `→ ${accountName(item.to_account_id)}`;
  return categoryName(item.category_id ?? null) ?? "";
}

const title = (item: Recurring) => item.description ?? (targetText(item) || t(`type.${item.type}`));

// What leaves and what comes in by itself, per month and per year.
// What the list adds up to, told: paid and received for the period picked in
// the label; and what is left out of it, said: amounts that change each
// time, the paused. What waits to be marked is said in its row.
// The period the totals are for: a month by default, half a year or a year
// picked in the label, kept in the address (?per=year).
const PERS = ["month", "half", "year"] as const;
type Per = (typeof PERS)[number];
const route = useRoute();
const router = useRouter();
const per = computed<Per>(() => PERS.find((p) => p === route.query.per) ?? "month");
const perMenu = computed<MenuItem[]>(() =>
  PERS.map((p) => ({
    label: t(`recurring.per.${p}`),
    checked: p === per.value,
    select: () => router.replace({ query: { ...route.query, per: p === "month" ? undefined : p } }),
  })),
);
// Half a year is half the year, in minor units.
function amountFor(c: { currency: string; month: string; year: string }) {
  if (per.value === "month") return c.month;
  if (per.value === "year") return c.year;
  const exponent = exponentOf(c.currency);
  return toDecimal(toMinor(c.year, exponent) / 2n, exponent);
}

const expense = computed(() =>
  mostAccountsFirst(costs(store.recurring, exponentOf, "expense"), (c) => c.currency),
);
const income = computed(() =>
  mostAccountsFirst(costs(store.recurring, exponentOf, "income"), (c) => c.currency),
);
const unpriced = computed(() => store.recurring.filter((r) => !r.paused_at && !r.amount));
const paused = computed(() => store.recurring.filter((r) => r.paused_at).map(title));
// Due today or before and not marked yet: said in their rows.
const waiting = computed(
  () => new Set(store.due.filter((d) => d.due_on <= localDate()).map((d) => d.recurring.id)),
);

const items = computed(() =>
  store.recurring.toSorted(
    (a, b) =>
      Number(!!a.paused_at) - Number(!!b.paused_at) || a.next_due_on.localeCompare(b.next_due_on),
  ),
);

const creating = ref(false);

const save = (item: Recurring, changes: Parameters<typeof updateRecurring>[1]) =>
  updateRecurring(item, changes).catch(failedToSave);

const unskip = (item: Recurring) =>
  item.last_due_on && unskipRecurring(item, item.last_due_on).catch(failedToSave);

const menu = (item: Recurring): MenuItem[] => [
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
  <UiPageHeader>
    {{ t("nav.recurring") }}
    <template #actions>
      <UiAddButton v-if="items.length" :label="t('empty.add_recurring')" @click="creating = true" />
    </template>
  </UiPageHeader>

  <section v-if="items.length" class="story">
    <!-- The period the sentence is about, a quiet label that is a menu. -->
    <UiMenu
      v-if="expense.length || income.length"
      :items="perMenu"
      trigger="text"
      caret
      class="per"
      :aria-label="t('recurring.per_label')"
    >
      {{ t(`recurring.per.${per}`) }}
    </UiMenu>
    <UiLead v-if="expense.length || income.length">
      <template v-if="expense.length">
        {{ t("recurring.you_pay") }}
        <template v-for="(c, i) in expense" :key="c.currency">
          <template v-if="i">{{ ` ${t("recurring.and")} ` }}</template>
          <UiMoney
            :value="amountFor(c)"
            :currency="c.currency"
            :exponent="exponentOf(c.currency)"
          /> </template
        >.
      </template>
      <template v-if="income.length">
        {{ t("recurring.you_get") }}
        <template v-for="(c, i) in income" :key="c.currency">
          <template v-if="i">{{ ` ${t("recurring.and")} ` }}</template>
          <UiMoney
            :value="amountFor(c)"
            :currency="c.currency"
            :exponent="exponentOf(c.currency)"
          /> </template
        >.
      </template>
    </UiLead>
    <UiNote v-if="unpriced.length">{{ t("recurring.unpriced") }}</UiNote>
    <UiNote v-if="paused.length">
      {{ t("recurring.paused_out", { names: paused.join(", ") }) }}
    </UiNote>
  </section>

  <!-- Nothing yet: what this page is for, instead of an empty grid. -->
  <UiEmpty
    v-if="items.length === 0"
    :title="t('recurring.empty_title')"
    :text="t('recurring.empty_text', { due: t('due.title') })"
  >
    <UiAddButton :label="t('empty.add_recurring')" @click="creating = true" />
  </UiEmpty>

  <div v-else class="table">
    <div class="head">
      <span>{{ t("recurring.column.name") }}</span>
      <span>{{ t("column.target") }}</span>
      <span>{{ t("column.account") }}</span>
      <span class="right">{{ t("column.amount") }}</span>
      <span>{{ t("recurring.column.schedule") }}</span>
      <span>{{ t("recurring.column.next") }}</span>
      <span />
    </div>

    <div v-for="item in items" :key="item.id" class="row" :class="{ paused: item.paused_at }">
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
          :value="targetValue(item)"
          :options="targetOptions(item.account_id)"
          :placeholder="t('operation.no_category')"
          @save="(value) => save(item, targetChanges(value))"
        />
      </span>
      <span class="cell account">
        <UiInlineCombobox
          :value="item.account_id"
          :options="accountOptions"
          @save="(account_id) => save(item, { account_id })"
        />
      </span>
      <span class="cell amount right" :class="{ income: item.type === 'income' }">
        <UiInlineText
          :value="
            item.amount
              ? `${formatAmount(item.amount, exponentOf(item.currency), locale, item.currency)} ${item.currency}`
              : ''
          "
          :edit-value="plainAmount(item)"
          :placeholder="t('recurring.amount_varies')"
          clearable
          @save="(amount) => save(item, { amount: amount || null })"
        />
      </span>
      <span class="cell schedule">
        <UiInlineCombobox
          :value="`${item.unit}:${item.every}`"
          :options="scheduleOptions(`${item.unit}:${item.every}`)"
          @save="(value) => save(item, parseSchedule(value))"
        />
      </span>
      <span class="cell next muted">
        <template v-if="waiting.has(item.id)">
          <span class="late">{{ formatDay(item.next_due_on, locale) }}</span> ·
          <UiLink :to="{ name: 'operations' }" v-tip="t('recurring.waits')">{{
            t("recurring.mark")
          }}</UiLink>
        </template>
        <template v-else>
          {{ item.paused_at ? t("recurring.paused") : formatDay(item.next_due_on, locale) }}
        </template>
        <template v-if="item.auto && !item.paused_at"> · {{ t("recurring.auto") }}</template>
        <span v-if="item.last_skipped && item.last_due_on" class="skipped">
          {{ t("recurring.skipped", { date: formatDay(item.last_due_on, locale) }) }} ·
          <UiButton variant="link" @click="unskip(item)">{{ t("recurring.unskip") }}</UiButton>
        </span>
      </span>
      <span class="cell actions">
        <UiMenu
          :items="menu(item)"
          align="end"
          trigger="dots"
          class="row-menu"
          :aria-label="t('row.actions')"
        />
      </span>
    </div>
  </div>

  <NewRecurringDialog v-model:open="creating" />
</template>

<style scoped>
.story {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
  max-width: 640px;
  margin-bottom: var(--space-5);
}
/* Reads as a label, opens as a menu. */
.story :deep(.per) {
  align-self: flex-start;
  font-size: var(--text-sm);
}
.late {
  color: var(--danger);
}
.table {
  --cols: minmax(0, 1.2fr) minmax(0, 1fr) minmax(0, 0.8fr) 130px 120px 190px 28px;
}
.head,
.row {
  display: grid;
  grid-template-columns: var(--cols);
  gap: 0 var(--space-3);
  align-items: center;
  padding: 0 var(--space-2);
}
.head {
  padding-bottom: var(--space-2);
  border-bottom: 1px solid var(--rule-strong);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 500;
}
.row {
  min-height: var(--row-h);
  border-bottom: 1px solid var(--rule);
}
.row:last-child {
  border-bottom: 0;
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
.actions {
  display: flex;
  justify-content: flex-end;
}
/* The menu trigger is rendered by UiMenu, out of this component's scope. */
.row :deep(.row-menu) {
  opacity: 0;
}
.row:hover :deep(.row-menu),
.row :deep(.row-menu:focus-visible),
.row :deep(.row-menu[data-state="open"]) {
  opacity: 1;
}
.skipped {
  display: block;
  font-size: var(--text-sm);
}
.skipped :deep(.link) {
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
@media (hover: none) {
  .row :deep(.row-menu) {
    opacity: 1;
  }
}
</style>
