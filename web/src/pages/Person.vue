<script setup lang="ts">
import { PhHandHeart } from "@phosphor-icons/vue";
import { computed, ref, watch } from "vue";
import { useRoute } from "vue-router";
import UiColumn from "@/ui/UiColumn.vue";
import NotFoundPlace from "@/app/NotFoundPlace.vue";
import type { Account, Transaction } from "@/lib/api/types";
import { ask } from "@/ui/confirm";
import { accountsOf, store } from "@/workspace/store";
import { personHistory, post } from "@/workspace/transactions";
import { updatePerson } from "@/workspace/people";
import { formatDay } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { money } from "@/lib/money/show";
import { failedToLoad, failedToSave } from "@/app/notice";
import { plain, stateOf } from "@/people/debt";
import DebtHistory from "@/people/DebtHistory.vue";
import DebtMoves from "@/people/DebtMoves.vue";
import { steps, storyOf } from "@/people/history";
import UiInlineText from "@/ui/UiInlineText.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";

// A person is a running settlement, not an account to browse by month: who
// owes whom and how much, how it came about, and the moves that fit it.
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

const timeline = computed(() => (person.value ? steps(history.value, person.value.id) : []));
const open = computed(() => accounts.value.filter((a) => stateOf(a.balance) !== "settled"));

// Under what is owed in a currency, its totals since it was last settled,
// once there are more moves than the history right below shows at a glance.
function story(a: Account) {
  const { made, back, moves } = storyOf(timeline.value, a.currency);
  if (moves <= 2) return "";
  const owesMe = stateOf(a.balance) === "owes_me";
  const sum = (amount: string) => ({ amount: money(amount, a.currency) });
  const parts = [
    made && t(owesMe ? "person.story.gave" : "person.story.took", sum(made)),
    back && t(owesMe ? "person.story.got_back" : "person.story.paid_back", sum(back)),
  ].filter(Boolean);
  return parts.join(", ");
}

// Forgiving closes a balance without money moving: what they owed me is
// written off as an expense, what I owed them is forgiven as income. Rare
// and weighty, apart under the moves.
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
  <UiColumn v-if="person">
    <!-- As an account's page: the person's name quietly over what is owed
         (the page's heading; renamed by a click, a note after it), the
         figure in the middle, what it is under it in one line. -->
    <section class="state">
      <h1 class="caption">
        <span class="name">
          <UiInlineText :value="person.name" @save="(name) => save({ name })" />
          <!-- A note after the name; with none, the way to add one shows only
               under the pointer, beside the name, not moving it. -->
          <span class="note" :class="{ empty: !person.description }">
            ·
            <UiInlineText
              :value="person.description ?? ''"
              :placeholder="t('person.add_description')"
              clearable
              @save="(text) => save({ description: text || null })"
            />
          </span>
        </span>
      </h1>
      <!-- Only what is owed; a closed currency says nothing, its story is below. -->
      <div v-for="a in open" :key="a.id" class="owed">
        <UiMoney
          format="full"
          :value="plain(a.balance)"
          :currency="a.currency"
          class="balance-amount"
          :class="stateOf(a.balance)"
        />
        <p class="line">
          {{ t(stateOf(a.balance) === "owes_me" ? "person.owes_me" : "person.i_owe")
          }}<template v-if="story(a)"> · {{ story(a) }}</template>
        </p>
      </div>
      <!-- Nothing owed: one plain sentence in place of a sum, with the one
           fact worth having, when it was settled; before any debt, what the
           page is for. -->
      <p v-if="!open.length" class="none">
        {{
          timeline.length
            ? t("person.none", { date: formatDay(timeline[0]!.tx.occurred_on, locale) })
            : t("person.none_yet")
        }}
      </p>
    </section>

    <DebtMoves :person-id="person.id" :open="open" />
    <!-- Rare and weighty, apart: closing a debt with no money moving. -->
    <UiList v-if="open.length" class="apart">
      <UiListItem
        v-for="a in open"
        :key="a.id"
        button
        :danger="stateOf(a.balance) === 'owes_me'"
        :icon="PhHandHeart"
        :title="forgiveLabel(a)"
        @click="forgive(a)"
      />
    </UiList>

    <DebtHistory class="history" :timeline="timeline" />
  </UiColumn>
  <NotFoundPlace v-else :title="t('person.not_found')" />
</template>

<style scoped>
/* In the middle, as an account's figure: the name, then how much. */
.state {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--space-3);
  margin: var(--space-4) 0 var(--space-6);
  text-align: center;
}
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
.name {
  position: relative;
  display: inline-flex;
  gap: var(--space-1);
}
.note {
  display: inline-flex;
  gap: var(--space-1);
}
.note.empty {
  position: absolute;
  left: 100%;
  padding-left: var(--space-1);
  white-space: nowrap;
  opacity: 0;
}
.caption:hover .note.empty,
.note.empty:focus-within {
  opacity: 1;
}
.owed {
  display: flex;
  flex-direction: column;
  align-items: center;
}
.balance-amount {
  font-size: var(--text-figure);
  letter-spacing: var(--tracking-tight);
  font-weight: 600;
}
.balance-amount.i_owe {
  color: var(--danger);
}
.line {
  margin: var(--space-1) 0 0;
  color: var(--secondary);
}
.none {
  margin: 0;
  font-size: var(--text-lg);
}
.apart {
  margin-top: var(--space-3);
}
.history {
  margin-top: var(--space-6);
}
</style>
