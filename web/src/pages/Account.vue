<script setup lang="ts">
import {
  PhArchive,
  PhArrowCounterClockwise,
  PhListBullets,
  PhPencilSimple,
  PhRepeat,
  PhTrash,
} from "@phosphor-icons/vue";
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from "reka-ui";
import { computed, ref, watch } from "vue";
import { RouterLink, useRoute, useRouter } from "vue-router";
import { ask } from "@/ui/confirm";
import type { Account, AccountActivity, AccountRemoval } from "@/lib/api/types";
import RemoveAccountDialog from "@/accounts/RemoveAccountDialog.vue";
import {
  accountActivity,
  accountRemoval,
  deleteAccount,
  updateAccount,
} from "@/workspace/accounts";
import { store } from "@/workspace/store";
import { count, locale, t } from "@/lib/i18n";
import { isZero, negate, sumDecimals } from "@/lib/money";
import { failedToLoad, failedToSave } from "@/app/notice";
import NotFoundPlace from "@/app/NotFoundPlace.vue";
import { LIABILITY_TYPES } from "@/transactions/rows";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import { payableOn } from "@/recurring/due";
import { localDate, monthRange } from "@/lib/dates";
import BalanceForm from "@/accounts/BalanceForm.vue";
import UiColumn from "@/ui/UiColumn.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import UiMoney from "@/ui/UiMoney.vue";

const route = useRoute();
const router = useRouter();
const account = computed(() => store.accounts.find((a) => a.id === route.params.id));
const liability = computed(() => !!account.value && LIABILITY_TYPES.has(account.value.type));
// The API speaks in the natural sign of the account; debts are shown negative.
const shown = (amount: string) => (liability.value ? negate(amount) : amount);
const balance = computed(() => shown(account.value?.balance ?? "0"));

const activity = ref<AccountActivity | null>(null);

// The movement said under the balance: this month's in and out.
const thisMonth = localDate().slice(0, 7);
watch(
  [() => account.value?.id, () => account.value?.balance],
  async () => {
    activity.value = null;
    if (!account.value) return;
    const { from, to } = monthRange(thisMonth);
    activity.value = await accountActivity(account.value.id, from, to).catch((e) => {
      failedToLoad(e);
      return null;
    });
  },
  { immediate: true },
);

const summary = computed(() => {
  const a = activity.value;
  if (!a) return null;
  const [up, down] = liability.value ? [a.outflow, a.inflow] : [a.inflow, a.outflow];
  return {
    start: shown(a.opening_balance),
    income: up,
    outgo: down,
    adjusted: isZero(a.adjusted) ? null : shown(a.adjusted),
    end: shown(a.closing_balance),
    change: sumDecimals([shown(a.closing_balance), negate(shown(a.opening_balance))]),
  };
});

// The month as said after "за" / "in": "ноябрь", "November".
const monthWord = new Intl.DateTimeFormat(locale.value, { month: "long" }).format(new Date());
const moves = computed(() =>
  (["income", "outgo", "adjusted"] as const).filter((key) => summary.value?.[key] !== null),
);

// The kind after the name, unless the name already says it.
const kind = computed(() => {
  const name = account.value && t(`account_type.${account.value.type}`);
  return name === account.value?.name ? undefined : name;
});

const due = computed(() => (account.value ? payableOn(account.value.id) : []));
const hasRecurring = computed(() =>
  store.recurring.some(
    (r) => r.account_id === account.value?.id || r.to_account_id === account.value?.id,
  ),
);

const rename = (name: string) =>
  account.value && updateAccount(account.value.id, { name }).catch(failedToSave);
// Rare and weighty, the account's own actions live in its ⋯, not by the
// balance: archiving asks first (a menu has no room for an inline "sure?"),
// bringing back does not, deleting opens the choice of what becomes of it.
async function archive() {
  const a = account.value;
  if (!a) return;
  const sure = await ask({
    title: t("account.archive_title", { name: a.name }),
    text: t("account.archive_text"),
    confirm: t("account.archive"),
  });
  if (sure) await updateAccount(a.id, { archived: true }).catch(failedToSave);
}

const unarchive = () =>
  account.value && updateAccount(account.value.id, { archived: false }).catch(failedToSave);

// An empty account (an input mistake) goes after a plain "sure?"; one with
// history opens the choice of what becomes of its operations.
const removal = ref<{ account: Account; preview: AccountRemoval } | null>(null);
const removing = ref(false);

async function removeAccount() {
  const a = account.value;
  if (!a) return;
  const preview = await accountRemoval(a.id).catch(failedToSave);
  if (!preview) return;
  if (!preview.empty) {
    removal.value = { account: a, preview };
    removing.value = true;
    return;
  }
  const sure = await ask({
    title: t("account.delete_title", { name: a.name }),
    text: t("account.delete_text"),
    confirm: t("account.delete"),
    danger: true,
  });
  if (!sure) return;
  await deleteAccount(a.id).then(leave, failedToSave);
}

const leave = () => router.push({ name: "transactions" });

// A click on the balance opens a card under it to set the real one.
const settingBalance = ref(false);
</script>

<template>
  <UiColumn v-if="account">
    <!-- The figure is the page: the account's name over it, quietly (the
         page's heading; renamed by a click), its kind after it. -->
    <section class="summary">
      <h1 class="caption">
        <UiInlineText :value="account.name" :disabled="!!account.person_id" @save="rename" />
        <span v-if="kind">· {{ kind }}</span>
        <template v-if="account.person_id">
          ·
          <RouterLink
            class="person-link ui-quiet-line"
            :to="{ name: 'person', params: { id: account.person_id } }"
            >{{ t("person.all_debts") }}</RouterLink
          >
        </template>
        <span v-if="account.archived_at">· {{ t("account.archived") }}</span>
      </h1>
      <!-- The number itself is what one corrects: a click opens a card
           under it; the page beneath does not move. -->
      <PopoverRoot v-model:open="settingBalance">
        <PopoverTrigger
          class="balance ui-hover-fill"
          :disabled="!!account.archived_at"
          v-tip="account.archived_at || settingBalance ? undefined : t('balance.title')"
        >
          <UiMoney
            format="full"
            :value="balance"
            :currency="account.currency"
            :class="{ negative: balance.startsWith('-') }"
          />
        </PopoverTrigger>
        <PopoverPortal>
          <PopoverContent class="balance-pop" side="bottom" align="center" :side-offset="8">
            <BalanceForm :account="account" @done="settingBalance = false" />
          </PopoverContent>
        </PopoverPortal>
      </PopoverRoot>
      <!-- What moved it this month, one line: the change, green or red as the
           home page's, then what came in and went out. -->
      <p v-if="summary" class="movement">
        <template v-if="!isZero(summary.change)">
          <UiMoney
            :value="summary.change"
            :currency="account.currency"
            :code="false"
            sign="always"
            :class="summary.change.startsWith('-') ? 'down' : 'up'"
          />
          {{ t("account.over_month", { month: monthWord }) }}
        </template>
        <template v-for="(key, i) in moves" :key="key">
          <template v-if="i || !isZero(summary.change)"> · </template>
          {{ t(`account.month_${key === "income" ? "in" : key === "outgo" ? "out" : key}`) }}
          <UiMoney :value="summary[key]!" :currency="account.currency" :code="false" />
        </template>
      </p>
    </section>

    <!-- What one does with it, as rows that lead on; the rare and weighty
         apart, under it. -->
    <UiList class="actions">
      <UiListItem
        :to="{ name: 'transactions', query: { account: account.id } }"
        :icon="PhListBullets"
        :title="t('account.ops')"
      />
      <UiListItem
        v-if="!account.archived_at"
        button
        :icon="PhPencilSimple"
        :title="t('balance.title')"
        @click="settingBalance = true"
      />
      <UiListItem
        v-if="hasRecurring"
        :to="{ name: 'recurring' }"
        :icon="PhRepeat"
        :title="t('nav.recurring')"
        :meta="due.length ? count('count.due', due.length) : undefined"
      />
    </UiList>
    <UiList class="actions">
      <UiListItem
        button
        :icon="account.archived_at ? PhArrowCounterClockwise : PhArchive"
        :title="account.archived_at ? t('account.unarchive') : t('account.archive')"
        @click="account.archived_at ? unarchive() : archive()"
      />
      <UiListItem
        button
        danger
        :icon="PhTrash"
        :title="t('account.delete_more')"
        @click="removeAccount"
      />
    </UiList>
  </UiColumn>
  <NotFoundPlace v-else :title="t('account.not_found')" />
  <!-- Outside the account's block: deleting it must not unmount the dialog
       before it reports back. -->
  <RemoveAccountDialog
    v-if="removal"
    v-model:open="removing"
    :account="removal.account"
    :removal="removal.preview"
    @deleted="leave"
  />
</template>

<style scoped>
/* The page's heading, said quietly: the figure under it is the page. */
.caption {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 0 var(--space-1);
  margin: 0;
  color: var(--muted);
  font-size: var(--text);
  font-weight: 400;
}
/* The figure in the middle, under the title, a clear step apart: what it
   is, then how much. */
.summary {
  display: flex;
  flex-direction: column;
  align-items: center;
  margin: var(--space-4) 0 var(--space-6);
  text-align: center;
}
.actions + .actions {
  margin-top: var(--space-3);
}

.up {
  color: var(--income);
}
.down {
  color: var(--danger);
}
.summary {
  margin-bottom: var(--space-5);
}
.balance {
  display: block;
  width: fit-content;
  color: inherit;
  font: inherit;
  font-size: var(--text-figure);
  letter-spacing: var(--tracking-tight);
  font-weight: 600;
}
.balance .negative {
  color: var(--danger);
}
/* The month in one line: the change first, coloured, the rest quieter. */
.movement {
  margin: var(--space-1) 0 0;
  color: var(--secondary);
}
.muted {
  color: var(--muted);
}
.person-link {
  color: var(--accent);
}
</style>
