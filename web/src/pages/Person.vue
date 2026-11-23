<script setup lang="ts">
import { PhArrowDownLeft, PhArrowUpRight, PhHandHeart } from "@phosphor-icons/vue";
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from "reka-ui";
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
import { isZero } from "@/lib/money";
import { money } from "@/lib/money/show";
import { failedToLoad, failedToSave } from "@/ui/notice";
import DebtCard from "@/people/DebtCard.vue";
import { steps, storyOf } from "@/people/history";
import UiButton from "@/ui/UiButton.vue";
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

// Money given to the person, or got from them, whatever the words.
const given = new Set(["lend", "repay"]);
const got = new Set(["borrow", "get_back"]);

const timeline = computed(() => (person.value ? steps(history.value, person.value.id) : []));
// The account and what the user wrote: after the step on a wide page, a
// quiet line under it on a narrow one.
const details = (step: (typeof timeline.value)[number]) =>
  [step.mine, step.tx.description].filter(Boolean).join(" · ");

// Plus: they owe me; minus: I owe them. Shown as words and a plain amount.
type State = "owes_me" | "i_owe" | "settled";
const stateOf = (balance: string): State =>
  balance.startsWith("-") ? "i_owe" : !isZero(balance) ? "owes_me" : "settled";
const plain = (amount: string) => amount.replace(/^-/, "");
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

// On this page every step is about the debt, so its name says only who
// moved the money.
const stepName = (kind: string) =>
  kind in shortSteps ? t(shortSteps[kind]!) : t(`person.step.${kind}` as Parameters<typeof t>[0]);
const shortSteps: Record<string, Parameters<typeof t>[0]> = {
  lend: "person.short.lend",
  repay: "person.short.repay",
  borrow: "person.short.borrow",
  get_back: "person.short.get_back",
};

// The moves fit the debt: what is owed is settled first (the whole sum,
// to edit for a part), then more of the same; with nothing owed, either
// way. One card at a time opens under its button.
type Move = {
  key: string;
  label: string;
  direction: "to" | "from";
  amount?: string;
  currency?: string;
  primary: boolean;
};
const moves = computed<Move[]>(() => {
  const several = open.value.length > 1;
  const settling = open.value.map((a): Move => {
    const owesMe = stateOf(a.balance) === "owes_me";
    const label = t(owesMe ? "person.move.get_back" : "person.move.repay");
    return {
      key: `settle-${a.id}`,
      label: several ? `${label} · ${a.currency}` : label,
      direction: owesMe ? "from" : "to",
      amount: plain(a.balance),
      currency: a.currency,
      primary: true,
    };
  });
  if (open.value.length === 1) {
    const owesMe = stateOf(open.value[0]!.balance) === "owes_me";
    return [
      ...settling,
      {
        key: "more",
        label: t(owesMe ? "person.move.lend_more" : "person.move.borrow_more"),
        direction: owesMe ? "to" : "from",
        currency: open.value[0]!.currency,
        primary: false,
      },
    ];
  }
  return [
    ...settling,
    { key: "lend", label: t("person.move.lend"), direction: "to", primary: !several },
    { key: "borrow", label: t("person.move.borrow"), direction: "from", primary: false },
  ];
});
const moving = ref<string | null>(null);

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

      <div class="moves">
        <PopoverRoot
          v-for="m in moves"
          :key="m.key"
          :open="moving === m.key"
          @update:open="(now: boolean) => (moving = now ? m.key : null)"
        >
          <PopoverTrigger as-child>
            <UiButton
              :variant="m.primary ? 'primary' : undefined"
              :class="{ outlined: !m.primary }"
            >
              <PhArrowUpRight v-if="m.direction === 'to'" />
              <PhArrowDownLeft v-else />
              {{ m.label }}
            </UiButton>
          </PopoverTrigger>
          <PopoverPortal>
            <PopoverContent class="debt-pop" side="bottom" align="start" :side-offset="6">
              <DebtCard
                :person-id="person.id"
                :direction="m.direction"
                :amount="m.amount"
                :currency="m.currency"
                @done="moving = null"
              />
            </PopoverContent>
          </PopoverPortal>
        </PopoverRoot>
      </div>
    </section>

    <!-- A quiet label over the story, as "Недавние" over the home page's list. -->
    <h2 v-if="timeline.length" class="timeline-title">{{ t("transaction.history") }}</h2>
    <ol v-if="timeline.length" class="timeline">
      <li v-for="step in timeline" :key="`${step.tx.id}-${step.currency}`" class="step">
        <RouterLink :to="{ name: 'transactions', query: { op: step.tx.id } }" class="date">{{
          formatDay(step.tx.occurred_on, locale)
        }}</RouterLink>
        <!-- One line: what happened, how much, from or to which account and
             what the user wrote about it. -->
        <span class="what">
          <PhArrowUpRight v-if="given.has(step.kind)" class="arrow" />
          <PhArrowDownLeft v-else-if="got.has(step.kind)" class="arrow" />
          <span class="kind">{{ stepName(step.kind) }}</span>
          <UiMoney
            format="full"
            :value="plain(step.amount)"
            :currency="step.currency"
            class="step-amount"
          />
          <span v-if="details(step)" class="quiet note">· {{ details(step) }}</span>
        </span>
        <!-- The turns of the story: only where the debt came to zero. -->
        <span class="after">
          <template v-if="stateOf(step.after) === 'settled'">{{
            t("person.after.settled")
          }}</template>
        </span>
        <span v-if="details(step)" class="below">{{ details(step) }}</span>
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
.moves {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2);
  margin-top: var(--space-3);
}
/* Beside the main move, the others are framed: still buttons, a step back. */
.outlined {
  border: 1px solid var(--rule-strong);
}
/* As the tables: steps without lines, the one under the pointer lit as a
   soft rounded band. */
.timeline-title {
  margin: var(--space-2) 0 var(--space-1);
  padding-left: var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: normal;
}
.timeline {
  margin: 0;
  padding: 0;
  list-style: none;
}
.step {
  position: relative;
  display: grid;
  grid-template-columns: 110px minmax(0, 1fr) auto;
  gap: var(--space-3);
  align-items: baseline;
  padding: var(--space-3) var(--space-2);
  border-radius: var(--radius-lg);
}
.step:hover {
  background: var(--hover-soft);
}
.date {
  color: var(--muted);
  font-size: var(--text-sm);
  text-decoration: none;
}
.what {
  display: flex;
  align-items: baseline;
  gap: var(--space-2);
  min-width: 0;
  white-space: nowrap;
}
.arrow {
  flex: none;
  align-self: center;
  color: var(--muted);
}
.step-amount {
  font-weight: 600;
}
.quiet {
  color: var(--muted);
}
/* A long description gives way first, cut at the end. */
.note {
  overflow: hidden;
  text-overflow: ellipsis;
}
.after {
  color: var(--muted);
  font-size: var(--text-sm);
  text-align: right;
  white-space: nowrap;
}
.below {
  display: none;
}
/* Narrow: the date and the debt after on top, what happened under them,
   the account and the description below, quiet. */
@container (max-width: 640px) {
  .step {
    grid-template-columns: minmax(0, 1fr) auto;
    grid-template-areas:
      "date after"
      "what what"
      "below below";
    gap: var(--space-1) var(--space-3);
  }
  .date {
    grid-area: date;
  }
  .what {
    grid-area: what;
  }
  .what .note {
    display: none;
  }
  .below {
    display: block;
    grid-area: below;
    overflow: hidden;
    color: var(--muted);
    font-size: var(--text-sm);
    text-overflow: ellipsis;
    white-space: nowrap;
  }
  .after {
    grid-area: after;
  }
}
a.date:hover {
  color: var(--fg);
  text-decoration: underline;
}
</style>
