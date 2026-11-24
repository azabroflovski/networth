<script setup lang="ts">
import { PhHandHeart } from "@phosphor-icons/vue";
import { computed, ref, watch } from "vue";
import { useRoute } from "vue-router";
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
import { type MenuItem } from "@/ui/UiMenu.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
import UiSettingsMenu from "@/ui/UiSettingsMenu.vue";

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
  return `${parts.join(", ")}.`;
}

// Forgiving closes a balance without money moving: what they owed me is
// written off as an expense, what I owed them is forgiven as income. Rare
// and weighty, it lives in the page's ⋯.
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

const menu = computed<MenuItem[]>(() =>
  open.value.map((a) => ({ label: forgiveLabel(a), icon: PhHandHeart, select: () => forgive(a) })),
);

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
      <template v-if="menu.length" #actions>
        <UiSettingsMenu :items="menu" :label="t('row.actions')" />
      </template>
    </UiPageHeader>

    <section class="state">
      <!-- Only what is owed; a closed currency says nothing, its story is below. -->
      <div v-for="a in open" :key="a.id" class="owed">
        <p class="label">
          {{ t(stateOf(a.balance) === "owes_me" ? "person.owes_me" : "person.i_owe") }}
        </p>
        <UiMoney
          format="full"
          :value="plain(a.balance)"
          :currency="a.currency"
          class="balance-amount"
          :class="stateOf(a.balance)"
        />
        <p v-if="story(a)" class="story">{{ story(a) }}</p>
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

      <DebtMoves :person-id="person.id" :open="open" />
    </section>

    <DebtHistory v-if="timeline.length" :timeline="timeline" />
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
.owed {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
}
.story {
  margin: 0;
  color: var(--muted);
  font-size: var(--text-sm);
}
/* As the net worth on the home page: a quiet label, the figure under it. */
.label {
  margin: 0;
  color: var(--muted);
}
.balance-amount {
  font-size: var(--text-figure);
  letter-spacing: var(--tracking-tight);
  font-weight: 600;
}
.balance-amount.i_owe {
  color: var(--danger);
}
.none {
  margin: 0;
}
</style>
