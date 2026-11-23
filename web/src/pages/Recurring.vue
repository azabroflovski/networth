<script setup lang="ts">
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from "reka-ui";
import { payableNow } from "@/recurring/due";
import { PhCheck, PhLightning, PhPause, PhPlay, PhTrash } from "@phosphor-icons/vue";
import { computed, ref, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import type { Recurring } from "@/lib/api/types";
import { ask } from "@/ui/confirm";
import type { RecurringCosts } from "@/lib/api/types";
import { mostAccountsFirst } from "@/rates/choice";
import {
  deleteRecurring,
  recurringCosts,
  unskipRecurring,
  updateRecurring,
} from "@/workspace/recurring";
import { refresh } from "@/workspace/load";
import { store } from "@/workspace/store";
import { formatDay, localDate } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { retryText, useJob, when } from "@/workspace/jobs";
import { moneyExact } from "@/lib/money/show";
import { exponentOf } from "@/lib/money";
import { shareOfIncome } from "@/recurring/costs";
import { failedToSave } from "@/ui/notice";
import { accountOptions, categoryName } from "@/transactions/options";
import DuePay from "@/recurring/DuePay.vue";
import NewRecurringDialog from "@/recurring/NewRecurringDialog.vue";
import { parseSchedule } from "@/recurring/schedule";
import { scheduleOptions, targetChanges, targetOptions, targetValue } from "@/recurring/targets";
import UiAddButton from "@/ui/UiAddButton.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCallout from "@/ui/UiCallout.vue";
import UiEmpty from "@/ui/UiEmpty.vue";
import UiInlineCombobox from "@/ui/UiInlineCombobox.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import UiNote from "@/ui/UiNote.vue";
import UiMoney from "@/ui/UiMoney.vue";
import Estimate from "@/rates/Estimate.vue";
import UiLead from "@/ui/UiLead.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";

const accountName = (id: string | null | undefined) =>
  store.accounts.find((a) => a.id === id)?.name ?? "";

function targetText(item: Recurring) {
  if (item.type === "transfer") return `→ ${accountName(item.to_account_id)}`;
  return categoryName(item.category_id ?? null) ?? "";
}

const title = (item: Recurring) => item.description ?? (targetText(item) || t(`type.${item.type}`));

// What the list adds up to, in one sentence: spent and received each month or
// each year (its first words are a menu, "Каждый месяц", kept in the
// address: ?per=year),
// all of it estimated in the base currency when there is a rate for every
// currency (a click tells how), else each currency's, the one with most
// accounts first; the amounts stand out. Then what they mean: the share of
// regular income spent, on a line of its own, quieter. A payment with no
// fixed amount is said in its row.
const PERS = ["month", "year"] as const;
type Per = (typeof PERS)[number];
const route = useRoute();
const router = useRouter();
const per = computed<Per>({
  get: () => PERS.find((p) => p === route.query.per) ?? "month",
  set: (p) => router.replace({ query: { ...route.query, per: p === "month" ? undefined : p } }),
});
const perMenu = computed<MenuItem[]>(() =>
  PERS.map((p) => ({
    label: t(`recurring.per.${p}`),
    checked: p === per.value,
    select: () => (per.value = p),
  })),
);
const amountFor = (c: { month: string; year: string }) => c[per.value];

// Counted by the server, again whenever the templates change.
const costs = ref<RecurringCosts | null>(null);
watch(
  () => store.recurring,
  async () => {
    costs.value = await recurringCosts().catch(() => null);
  },
  { immediate: true },
);
const sideOf = (type: "expense" | "income") => {
  const side = costs.value?.[type];
  if (!side) return null;
  const currencies = mostAccountsFirst(side.currencies, (c) => c.currency);
  if (!currencies.length) return null;
  const total = side.total[per.value];
  const estimated = currencies.length > 1 && !total.missing.length ? total : null;
  const [first, ...rest] = currencies;
  return {
    estimated,
    // The one amount shown large, when not estimated.
    main: estimated ? null : { amount: amountFor(first!), currency: first!.currency },
    rest: estimated ? [] : rest,
  };
};
const paid = computed(() => sideOf("expense"));
const got = computed(() => sideOf("income"));
const amountOf = (side: ReturnType<typeof sideOf>) =>
  side?.estimated
    ? { amount: side.estimated.amount, currency: side.estimated.currency }
    : (side?.main ?? null);
// Spent, then received: the sides with anything in them.
const sides = computed(() =>
  (
    [
      ["spend", paid.value],
      ["get", got.value],
    ] as const
  ).flatMap(([key, side]) =>
    side
      ? [
          {
            key,
            estimated: side.estimated,
            amounts: side.main
              ? [
                  side.main,
                  ...side.rest.map((c) => ({ amount: amountFor(c), currency: c.currency })),
                ]
              : [],
          },
        ]
      : [],
  ),
);
const share = computed(() => {
  const p = amountOf(paid.value);
  return p ? shareOfIncome(p, amountOf(got.value), exponentOf(p.currency)) : null;
});

// Automatic payments are posted hourly; said only when it tells something: a
// check running, one that failed (with a retry), or one that posted today
// (where an operation nobody wrote came from). A check that posted something
// brings the page up to date.
const hasAuto = computed(() => store.recurring.some((r) => r.auto && !r.paused_at));
const autopay = useJob("recurring.post");
watch(
  () => autopay.job.value?.running,
  (running, before) => before && !running && refresh(),
);
const autopayText = computed(() => {
  const j = autopay.job.value;
  if (!j) return "";
  if (j.running) return t("autopay.running");
  if (!j.last_run_at) return "";
  const at = when(j.last_run_at);
  if (j.failed) return `${t("autopay.failed", { when: at })} ${retryText(j)}`;
  const today = localDate(new Date(j.last_run_at)) === localDate();
  return j.posted && today ? t("autopay.posted", { when: at, n: j.posted }) : "";
});
// Due today or before and not marked yet: said in their rows.
// Payments waiting, by template: the oldest date, the only one payable.
const waiting = computed(() => new Map(payableNow().map((d) => [d.recurring.id, d])));
// The row whose paying card is open (from its date or its ⋯).
const paying = ref<string | null>(null);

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
  <UiPageHeader>
    {{ t("nav.recurring") }}
    <template #actions>
      <UiAddButton v-if="items.length" :label="t('empty.add_recurring')" @click="creating = true" />
    </template>
  </UiPageHeader>

  <!-- What it adds up to, in a sentence whose first words are the period's
       menu; the amounts stand out in it. Then what they mean. -->
  <UiLead v-if="sides.length" class="story">
    <UiMenu :items="perMenu" trigger="text" class="per" :aria-label="t('recurring.per_label')">
      {{ t(`recurring.per.${per}`) }}
    </UiMenu>
    <template v-for="(side, i) in sides" :key="side.key">
      {{ ` ${t(i ? "recurring.and_get" : `recurring.${side.key}`)} ` }}
      <span class="amounts">
        <Estimate v-if="side.estimated" :total="side.estimated" />
        <template v-for="(m, j) in side.amounts" :key="m.currency">
          {{ j ? ", " : "" }}<UiMoney :value="m.amount" :currency="m.currency" />
        </template> </span
      ><template v-if="i === sides.length - 1">.</template>
    </template>
  </UiLead>
  <p v-if="sides.length && share !== null" class="share">
    {{ t("recurring.share", { percent: share }) }}.
  </p>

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
          class="quiet"
          :value="targetValue(item)"
          :options="targetOptions(item.account_id)"
          searchable
          :placeholder="t('transaction.no_category')"
          @save="(value) => save(item, targetChanges(value))"
        />
      </span>
      <span class="cell account">
        <UiInlineCombobox
          class="quiet"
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
          class="quiet"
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
          <PopoverTrigger class="late" v-tip="t('due.pay')">{{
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
  <!-- A check that failed is a problem with a way out; the rest, a quiet
       line. -->
  <UiCallout
    v-if="hasAuto && autopay.job.value?.failed"
    tone="problem"
    class="autopay"
    :action="autopay.job.value.running || autopay.wait.value ? undefined : t('autopay.retry')"
    @act="autopay.run"
  >
    {{ autopayText }}
    <template v-if="autopay.wait.value">
      · {{ t("jobs.wait", { n: autopay.wait.value }) }}</template
    >
  </UiCallout>
  <UiNote v-else-if="hasAuto && autopayText" class="autopay">{{ autopayText }}</UiNote>

  <NewRecurringDialog v-model:open="creating" />
</template>

<style scoped>
/* The page's opening: what the list adds up to, and under it, quieter, what
   that means. */
.story {
  max-width: 760px;
  margin-bottom: var(--space-1);
}
.story:not(:has(+ .share)) {
  margin-bottom: var(--space-5);
}
.share {
  margin: 0 0 var(--space-5);
  color: var(--muted);
  font-size: var(--text-sm);
}
/* The period, as the first words: "Каждый месяц", the sentence's own text,
   no caret; a dotted underline says it can be clicked, as on an estimate. */
.story :deep(.per) {
  color: inherit;
  font: inherit;
  text-decoration: underline dotted var(--rule-strong);
  text-underline-offset: 4px;
}
.story :deep(.per:hover) {
  text-decoration-color: currentColor;
}
.amounts {
  color: var(--fg);
  font-weight: 600;
}
.autopay {
  margin-top: var(--space-3);
}
/* A date that waits: red, and a way to pay it. */
.late {
  padding: 0;
  border: 0;
  background: none;
  color: var(--danger);
  font: inherit;
  cursor: pointer;
}
.late:hover,
.late[data-state="open"] {
  text-decoration: underline;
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
/* As the operations table: quiet column titles over a soft line, rows
   parted by a fainter one kept off the edges, the row under the pointer lit
   as a soft rounded band. */
.head,
.row {
  position: relative;
}
.head {
  padding-bottom: var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
}
.row {
  min-height: var(--row-h);
  border-radius: var(--radius-lg);
}
/* Only the column titles are underlined; rows go without lines, as the
   transactions do, lit as a soft band under the pointer. */
.head::after {
  content: "";
  position: absolute;
  right: var(--space-2);
  bottom: 0;
  left: var(--space-2);
  height: 1px;
  background: var(--rule);
  pointer-events: none;
}
.row:hover {
  background: var(--hover-soft);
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
/* The menu trigger is rendered by UiMenu, out of this component's scope.
   Always there, faintly; clear on the row under the pointer. */
.row :deep(.row-menu) {
  opacity: 0.3;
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
