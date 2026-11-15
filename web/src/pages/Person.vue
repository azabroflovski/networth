<script setup lang="ts">
import { PhArrowDownLeft, PhArrowUpRight, PhHandshake, PhX } from "@phosphor-icons/vue";
import { isZero } from "@/money";
import { computed, nextTick, ref, watch } from "vue";
import { useRoute } from "vue-router";
import NotFoundPlace from "@/NotFoundPlace.vue";
import type { Account, Transaction } from "@/api/types";
import { ask } from "@/confirm";
import {
  accountsOf,
  exponentOf,
  personAccount,
  personHistory,
  post,
  store,
  updatePerson,
} from "@/data";
import { formatDay, localDate } from "@/dates";
import { locale, t } from "@/i18n";
import { failedToLoad, failedToSave } from "@/notice";
import { accountOptions } from "@/operations/options";
import { debtAction } from "@/operations/targets";
import { steps } from "@/people/history";
import { recentAccounts } from "@/recentAccounts";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiDatePicker from "@/ui/UiDatePicker.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import UiTextField from "@/ui/UiTextField.vue";
import { isOpenOwn } from "@/accounts";

// A person is a running settlement, not an account to browse by month: what
// is owed now, how it came about, and two moves — gave, got.
const route = useRoute();

const person = computed(() => store.people.find((p) => p.id === route.params.id));
const accounts = computed(() => (person.value ? accountsOf(person.value.id) : []));

const history = ref<Transaction[]>([]);
async function loadHistory() {
  if (!person.value) return;
  try {
    history.value = await personHistory(person.value.id);
  } catch (e) {
    failedToLoad(e);
  }
}
// Any change of the balances (a payment here or elsewhere) reloads the story.
watch(
  () => [person.value?.id, accounts.value.map((a) => `${a.id}:${a.balance}`).join()],
  loadHistory,
  { immediate: true },
);

// Money given to the person, or got from them, whatever the words.
const given = new Set(["lend", "repay"]);
const got = new Set(["borrow", "get_back"]);

const timeline = computed(() => (person.value ? steps(history.value, person.value.id) : []));

// Plus: they owe me; minus: I owe them. Shown as words and a plain amount.
type State = "owes_me" | "i_owe" | "settled";
const stateOf = (balance: string): State =>
  balance.startsWith("-") ? "i_owe" : !isZero(balance) ? "owes_me" : "settled";
const plain = (amount: string) => amount.replace(/^-/, "");
const open = computed(() => accounts.value.filter((a) => stateOf(a.balance) !== "settled"));

// Money for a payment comes from (or goes to) an account in the currency,
// the recently used one first.
function ownAccountIn(currency: string) {
  const own = store.accounts.filter((a) => a.currency === currency && isOpenOwn(a));
  return recentAccounts.value.find((id) => own.some((a) => a.id === id)) ?? own[0]?.id ?? null;
}

// The form for one move with the person.
type Form = {
  direction: "to" | "from";
  amount: string | null;
  accountId: string | null;
  description: string;
  date: string;
};
const form = ref<Form | null>(null);
const formEl = ref<HTMLElement>();
const saving = ref(false);

async function start(direction: "to" | "from", amount: string | null = null, currency?: string) {
  const accountId = currency
    ? ownAccountIn(currency)
    : (recentAccounts.value.find((id) => accountOptions.value.some((o) => o.value === id)) ??
      accountOptions.value[0]?.value ??
      null);
  form.value = { direction, amount, accountId, description: "", date: localDate() };
  await nextTick();
  formEl.value?.querySelector<HTMLInputElement>("input[inputmode=decimal]")?.focus();
}

// Settling a balance: they pay me back, or I pay them, the whole amount.
const settle = (a: Account) =>
  start(stateOf(a.balance) === "owes_me" ? "from" : "to", plain(a.balance), a.currency);

const currencyOfAccount = (id: string | null) => store.accounts.find((a) => a.id === id)?.currency;

// The note's example fits what the move will be: a loan wants "until
// payday", a repayment does not.
const notePlaceholder = computed(() => {
  const f = form.value;
  if (!f || !person.value) return t("person.note.lend");
  return t(
    `person.note.${debtAction(person.value.id, f.direction, currencyOfAccount(f.accountId))}`,
  );
});

async function submit() {
  const f = form.value;
  const currency = currencyOfAccount(f?.accountId ?? null);
  if (!f || !f.amount || !f.accountId || !currency || !person.value || saving.value) return;
  saving.value = true;
  try {
    const theirs = await personAccount(person.value.id, currency);
    const [from, to] = f.direction === "to" ? [f.accountId, theirs.id] : [theirs.id, f.accountId];
    await post({
      type: "transfer",
      from_account_id: from,
      to_account_id: to,
      amount: f.amount,
      description: f.description.trim() || null,
      occurred_on: f.date,
    });
    form.value = null;
  } catch (e) {
    failedToSave(e);
  } finally {
    saving.value = false;
  }
}

function onFormKey(event: KeyboardEvent) {
  if (event.defaultPrevented) return;
  if (event.key === "Escape") form.value = null;
  if (event.key === "Enter") {
    event.preventDefault();
    submit();
  }
}

// Forgiving closes a balance without money moving: what they owed me is
// written off as an expense, what I owed them is forgiven as income.
// Forgiving is a move of money like giving and getting, so it sits with
// them, quieter: the debt in one currency written off, or mine forgiven.
function forgiveLabel(a: Account) {
  const owesMe = stateOf(a.balance) === "owes_me";
  if (open.value.length > 1)
    return t(owesMe ? "person.write_off" : "person.forgiven_me", { currency: a.currency });
  return t(owesMe ? "person.write_off_short" : "person.forgiven_me_short");
}

async function forgive(a: Account) {
  const owesMe = stateOf(a.balance) === "owes_me";
  const sure = await ask({
    title: t(owesMe ? "person.write_off_title" : "person.forgiven_me_title"),
    text: t(owesMe ? "person.write_off_text" : "person.forgiven_me_text"),
    confirm: t(owesMe ? "person.write_off_confirm" : "person.forgiven_me_confirm"),
    danger: owesMe,
  });
  if (!sure) return;
  await post({
    type: owesMe ? "expense" : "income",
    account_id: a.id,
    lines: [{ amount: plain(a.balance), category_id: null }],
    description: t(owesMe ? "person.written_off" : "person.forgiven"),
  }).catch(failedToSave);
}

const save = (changes: { name?: string; description?: string | null }) =>
  person.value && updatePerson(person.value.id, changes).catch(failedToSave);
</script>

<template>
  <template v-if="person">
    <UiPageHeader>
      <UiInlineText :value="person.name" @save="(name) => save({ name })" />
      <template #subtitle>
        <UiInlineText
          :value="person.description ?? ''"
          :placeholder="t('person.add_description')"
          clearable
          @save="(text) => save({ description: text || null })"
        />
      </template>
    </UiPageHeader>

    <section class="state">
      <!-- Only what is owed; a closed currency says nothing, its story is below. -->
      <p v-for="a in open" :key="a.id" class="balance" :class="stateOf(a.balance)">
        <span class="label">{{ t(`person.${stateOf(a.balance)}`) }}</span>
        <UiMoney
          :value="plain(a.balance)"
          :currency="a.currency"
          :exponent="exponentOf(a.currency)"
          class="balance-amount"
        />
      </p>
      <p v-if="!open.length" class="balance settled">
        {{ accounts.length ? t("person.settled") : t("person.no_debts") }}
      </p>

      <div class="moves">
        <UiButton v-for="a in open" :key="a.id" variant="primary" @click="settle(a)">
          <PhHandshake />
          {{
            open.length > 1 ? t("person.settle_in", { currency: a.currency }) : t("person.settle")
          }}
        </UiButton>
        <UiButton @click="start('to')"><PhArrowUpRight /> {{ t("debt.gave") }}</UiButton>
        <UiButton @click="start('from')"><PhArrowDownLeft /> {{ t("debt.got") }}</UiButton>
        <UiButton v-for="a in open" :key="`forgive-${a.id}`" variant="quiet" @click="forgive(a)">
          {{ forgiveLabel(a) }}
        </UiButton>
      </div>
    </section>

    <form v-if="form" ref="formEl" class="move" @keydown="onFormKey" @submit.prevent="submit">
      <header class="move-head">
        <span class="move-what">
          <PhArrowUpRight v-if="form.direction === 'to'" />
          <PhArrowDownLeft v-else />
          {{ form.direction === "to" ? t("debt.gave") : t("debt.got") }}
        </span>
        <button type="button" class="close" :aria-label="t('entry.close')" @click="form = null">
          <PhX />
        </button>
      </header>
      <UiAmountField
        v-model="form.amount"
        :exponent="exponentOf(currencyOfAccount(form.accountId) ?? '')"
        :currency="currencyOfAccount(form.accountId)"
        placeholder="0"
      />
      <UiCombobox
        v-model="form.accountId"
        :options="accountOptions"
        :placeholder="t(form.direction === 'to' ? 'person.from_account' : 'person.to_account')"
      />
      <UiTextField v-model="form.description" :placeholder="notePlaceholder" />
      <UiDatePicker v-model="form.date" with-icon />
      <UiButton
        type="submit"
        variant="primary"
        :disabled="!form.amount || !form.accountId || saving"
      >
        {{ t("entry.submit") }}
      </UiButton>
    </form>

    <ol v-if="timeline.length" class="timeline">
      <li v-for="step in timeline" :key="step.tx.id" class="step">
        <RouterLink :to="{ name: 'operations', query: { op: step.tx.id } }" class="date">{{
          formatDay(step.tx.occurred_on, locale)
        }}</RouterLink>
        <span class="what">
          <span class="line">
            <PhArrowUpRight v-if="given.has(step.kind)" class="arrow" />
            <PhArrowDownLeft v-else-if="got.has(step.kind)" class="arrow" />
            {{ t(`person.step.${step.kind}`) }}
            <UiMoney
              :value="plain(step.amount)"
              :currency="step.currency"
              :exponent="exponentOf(step.currency)"
              class="step-amount"
            />
            <span v-if="step.mine" class="muted">
              {{ t(given.has(step.kind) ? "person.from" : "person.to", { account: step.mine }) }}
            </span>
          </span>
          <span v-if="step.tx.description" class="note">{{ step.tx.description }}</span>
        </span>
        <span class="after" :class="stateOf(step.after)">
          {{ t(`person.after.${stateOf(step.after)}`) }}
          <UiMoney
            v-if="stateOf(step.after) !== 'settled'"
            :value="plain(step.after)"
            :currency="step.currency"
            :exponent="exponentOf(step.currency)"
          />
        </span>
      </li>
    </ol>
  </template>
  <NotFoundPlace v-else :title="t('person.not_found')" />
</template>

<style scoped>
.state {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
  margin-bottom: var(--space-5);
}
.balance {
  display: flex;
  align-items: baseline;
  gap: var(--space-2);
  margin: 0;
}
.label {
  color: var(--muted);
}
.balance-amount {
  font-size: var(--text-figure);
  font-weight: 600;
}
.balance.i_owe .balance-amount {
  color: var(--danger);
}
.moves {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2);
  margin-top: var(--space-3);
}
.moves :deep(.btn:not(.primary)) {
  border: 1px solid var(--rule-strong);
}
.move {
  display: grid;
  grid-template-columns: 170px minmax(0, 1fr) minmax(0, 1.2fr) auto auto;
  gap: var(--space-2);
  align-items: center;
  margin-bottom: var(--space-5);
  padding: var(--space-3);
  border-radius: var(--radius);
  background: var(--hover);
}
/* What the form records, as its small heading, the close button across. */
.move-head {
  display: flex;
  grid-column: 1 / -1;
  align-items: center;
  justify-content: space-between;
  margin: calc(-1 * var(--space-1)) 0 0;
}
.move-what {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 500;
}
.close {
  display: inline-grid;
  place-items: center;
  width: 26px;
  height: 26px;
  padding: 0;
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  cursor: pointer;
}
.timeline {
  margin: 0;
  padding: 0;
  list-style: none;
  border-top: 1px solid var(--rule-strong);
}
.step:last-child {
  border-bottom: 0;
}
.step {
  display: grid;
  grid-template-columns: 110px minmax(0, 1fr) auto;
  gap: var(--space-3);
  align-items: baseline;
  padding: var(--space-3) var(--space-2);
  border-bottom: 1px solid var(--rule);
}
.date {
  color: var(--muted);
  font-size: var(--text-sm);
  text-decoration: none;
}
.what {
  display: flex;
  flex-direction: column;
  min-width: 0;
}
.line {
  display: flex;
  flex-wrap: wrap;
  align-items: baseline;
  gap: var(--space-1) var(--space-2);
}
.arrow {
  align-self: center;
  color: var(--muted);
}
.step-amount {
  font-weight: 600;
}
.note {
  color: var(--muted);
  font-size: var(--text-sm);
}
.after {
  color: var(--muted);
  font-size: var(--text-sm);
  text-align: right;
  white-space: nowrap;
}
.after.i_owe {
  color: var(--danger);
}
.muted {
  color: var(--muted);
}
/* Narrow: the date and the balance after on top, what happened under them;
   the form's fields one under another. */
@container (max-width: 640px) {
  .step {
    grid-template-columns: minmax(0, 1fr) auto;
    grid-template-areas:
      "date after"
      "what what";
    gap: var(--space-1) var(--space-3);
  }
  .date {
    grid-area: date;
  }
  .what {
    grid-area: what;
  }
  .after {
    grid-area: after;
  }
  .move {
    grid-template-columns: minmax(0, 1fr);
  }
}
a.date:hover {
  color: var(--fg);
  text-decoration: underline;
}
</style>
