<script setup lang="ts">
import { PhDotsThree, PhLightning, PhPause, PhPlay, PhTrash } from "@phosphor-icons/vue";
import { computed, ref } from "vue";
import type { Recurring } from "@/api/types";
import { ask } from "@/confirm";
import { deleteRecurring, exponentOf, store, unskipRecurring, updateRecurring } from "@/data";
import { formatDay } from "@/dates";
import { locale, t } from "@/i18n";
import { formatAmount } from "@/money";
import { showError } from "@/notice";
import { accountOptions, categoryName } from "@/operations/options";
import NewRecurringDialog from "@/recurring/NewRecurringDialog.vue";
import { costs, parseSchedule } from "@/recurring/schedule";
import { scheduleOptions, targetChanges, targetOptions, targetValue } from "@/recurring/targets";
import UiAddButton from "@/ui/UiAddButton.vue";
import UiButton from "@/ui/UiButton.vue";
import UiSegmented from "@/ui/UiSegmented.vue";
import UiInlineCombobox from "@/ui/UiInlineCombobox.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";

const fail = (e: unknown) => showError(e, (code) => t("error.save", { code }));

const accountName = (id: string | null | undefined) =>
  store.accounts.find((a) => a.id === id)?.name ?? "";

function targetText(item: Recurring) {
  if (item.type === "transfer") return `→ ${accountName(item.to_account_id)}`;
  return categoryName(item.category_id ?? null) ?? "";
}

const title = (item: Recurring) => item.description ?? (targetText(item) || t(`type.${item.type}`));

// What leaves and what comes in by itself, per month and per year.
const flows = computed(() =>
  (["expense", "income"] as const)
    .map((type) => ({ type, totals: costs(store.recurring, exponentOf, type) }))
    .filter((flow) => flow.totals.length),
);

const period = ref<"month" | "year">("month");

const items = computed(() =>
  store.recurring.toSorted(
    (a, b) =>
      Number(!!a.paused_at) - Number(!!b.paused_at) || a.next_due_on.localeCompare(b.next_due_on),
  ),
);

const creating = ref(false);

const save = (item: Recurring, changes: Parameters<typeof updateRecurring>[1]) =>
  updateRecurring(item, changes).catch(fail);

const unskip = (item: Recurring) =>
  item.last_due_on && unskipRecurring(item, item.last_due_on).catch(fail);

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
  if (sure) await deleteRecurring(item).catch(fail);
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
    <template v-if="flows.length" #subtitle>
      <span class="flows">
        <UiSegmented
          v-model="period"
          class="period"
          :options="[
            { value: 'month', label: t('recurring.per_month') },
            { value: 'year', label: t('recurring.per_year') },
          ]"
        />
        <span class="stats">
          <span v-for="flow in flows" :key="flow.type" class="stat">
            <span class="stat-label">{{ t(`recurring.flow.${flow.type}`) }}</span>
            <!-- Currencies in one line, so every figure is one line high. -->
            <span class="stat-value" :class="{ income: flow.type === 'income' }">
              <template v-for="(total, i) in flow.totals" :key="total.currency">
                <span v-if="i" class="stat-dot">·</span>
                <UiMoney
                  :value="total[period]"
                  :currency="total.currency"
                  :exponent="exponentOf(total.currency)"
                />
              </template>
            </span>
          </span>
        </span>
      </span>
    </template>
    <template #actions>
      <UiAddButton @click="creating = true" />
    </template>
  </UiPageHeader>

  <!-- Nothing yet: what this page is for, instead of an empty grid. -->
  <section v-if="items.length === 0" class="empty">
    <h2>{{ t("recurring.empty_title") }}</h2>
    <p>{{ t("recurring.empty_text", { due: t("due.title") }) }}</p>
  </section>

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
      <span class="cell">
        <UiInlineText
          :value="item.description ?? ''"
          :placeholder="title(item)"
          clearable
          @save="(description) => save(item, { description: description || null })"
        />
      </span>
      <span class="cell">
        <UiInlineCombobox
          :value="targetValue(item)"
          :options="targetOptions(item.account_id)"
          :placeholder="t('operation.no_category')"
          @save="(value) => save(item, targetChanges(value))"
        />
      </span>
      <span class="cell">
        <UiInlineCombobox
          :value="item.account_id"
          :options="accountOptions"
          @save="(account_id) => save(item, { account_id })"
        />
      </span>
      <span class="cell right" :class="{ income: item.type === 'income' }">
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
      <span class="cell">
        <UiInlineCombobox
          :value="`${item.unit}:${item.every}`"
          :options="scheduleOptions(`${item.unit}:${item.every}`)"
          @save="(value) => save(item, parseSchedule(value))"
        />
      </span>
      <span class="cell muted">
        {{ item.paused_at ? t("recurring.paused") : formatDay(item.next_due_on, locale) }}
        <template v-if="item.auto && !item.paused_at"> · {{ t("recurring.auto") }}</template>
        <span v-if="item.last_skipped && item.last_due_on" class="skipped">
          {{ t("recurring.skipped", { date: formatDay(item.last_due_on, locale) }) }} ·
          <UiButton variant="link" @click="unskip(item)">{{ t("recurring.unskip") }}</UiButton>
        </span>
      </span>
      <span class="cell actions">
        <UiMenu :items="menu(item)" align="end" class="row-menu" :aria-label="t('row.actions')">
          <PhDotsThree :size="18" weight="bold" />
        </UiMenu>
      </span>
    </div>
  </div>

  <NewRecurringDialog v-model:open="creating" />
</template>

<style scoped>
/* The period first, then what leaves and comes in for it. */
.flows {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: var(--space-2);
  margin: var(--space-3) 0 var(--space-2);
}
.stats {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2) var(--space-6);
}
.stat {
  display: flex;
  flex-direction: column;
}
.stat-label {
  color: var(--muted);
  font-size: var(--text-sm);
}
.stat-value {
  display: flex;
  flex-wrap: wrap;
  align-items: baseline;
  gap: 0 var(--space-2);
  color: var(--fg);
  font-size: var(--text-lg);
  font-weight: 600;
}
.stat-value.income {
  color: var(--income);
}
.stat-dot {
  color: var(--muted);
  font-weight: 400;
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
  display: inline-grid;
  place-items: center;
  width: 26px;
  height: 26px;
  border-radius: var(--radius);
  color: var(--muted);
  opacity: 0;
}
.row:hover :deep(.row-menu),
.row :deep(.row-menu:focus-visible),
.row :deep(.row-menu[data-state="open"]) {
  opacity: 1;
}
.row :deep(.row-menu:hover),
.row :deep(.row-menu[data-state="open"]) {
  color: var(--fg);
  background: var(--hover);
}
.skipped {
  display: block;
  font-size: var(--text-sm);
}
.skipped :deep(.link) {
  color: var(--fg);
}
.empty {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: var(--space-3);
  max-width: 520px;
  padding-top: var(--space-4);
}
.empty h2 {
  margin: 0;
  font-size: var(--text-lg);
  font-weight: 600;
}
.empty p {
  margin: 0;
  color: var(--muted);
}
</style>
