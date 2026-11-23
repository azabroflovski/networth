<script setup lang="ts">
import { PhArrowDownLeft, PhArrowUpRight } from "@phosphor-icons/vue";
import { formatDay } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import UiMoney from "@/ui/UiMoney.vue";
import { plain, stateOf } from "./debt";
import type { Step } from "./history";

// How the debt came about, newest first: one line a step, what happened,
// how much, the account and what the user wrote; a step that settled it
// says so. Each opens its operation.
defineProps<{ timeline: Step[] }>();

// Money given to the person, or got from them, whatever the words.
const given = new Set(["lend", "repay"]);
const got = new Set(["borrow", "get_back"]);

// The account and what the user wrote: after the step on a wide page, a
// quiet line under it on a narrow one.
const details = (step: Step) => [step.mine, step.tx.description].filter(Boolean).join(" · ");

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
</script>

<template>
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

<style scoped>
/* As the tables: steps without lines, the one under the pointer lit as a
   soft rounded band. */
.timeline-title {
  margin: var(--space-2) 0 var(--space-1);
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
  margin-inline: calc(-1 * var(--row-pad-x));
  padding: var(--space-3) var(--row-pad-x);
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
