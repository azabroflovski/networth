<script setup lang="ts">
import { computed, onMounted, ref, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import type { Rate, Rates } from "@/lib/api/types";
import { clearRate, currencyRates, setRate } from "@/workspace/rates";
import { refresh } from "@/workspace/load";
import { locale, t } from "@/lib/i18n";
import { retryText, useJob, when } from "@/workspace/jobs";
import { failedToLoad, failedToSave } from "@/app/notice";
import { rateSource } from "@/rates/describe";
import { formatRate } from "@/rates/format";
import { session } from "@/app/session";
import UiButton from "@/ui/UiButton.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import SourceRates from "./SourceRates.vue";

// Exchange rates: when the sources' were updated, and updating them now;
// each currency the workspace has accounts in against its base one, said
// the way people say it ("1 USD = 12 010,40 UZS"), with where the rate
// comes from. A rate is set in place from today, typed the way it is
// shown, and removed from today, the source's holding again. Below, every
// rate the sources have, to look at (?source=, so Back returns here).
const rates = ref<Rates | null>(null);
const load = async () => {
  try {
    rates.value = await currencyRates();
  } catch (e) {
    failedToLoad(e);
  }
};
onMounted(load);
watch(() => session.workspaceId, load);

const route = useRoute();
const router = useRouter();
const source = computed({
  get: () => (typeof route.query.source === "string" ? route.query.source : null),
  set: (name: string | null) =>
    router.replace({ query: { ...route.query, source: name ?? undefined } }),
});

const base = computed(() => rates.value?.base_currency ?? "");

// A currency without a rate is set the way it would be said against the
// base: one of it in the base.
const pairOf = (row: Rates["currencies"][number]) =>
  row.rate
    ? { unit: row.rate.unit, quote: row.rate.quote }
    : { unit: row.currency, quote: base.value };

async function save(pair: { unit: string; quote: string }, value: string) {
  try {
    const typed = value.replace(/\s/g, "").replace(",", ".");
    rates.value = await setRate(pair.unit, pair.quote, typed);
    await refresh();
  } catch (e) {
    failedToSave(e);
  }
}

async function remove(rate: Rate) {
  try {
    rates.value = await clearRate(rate.unit, rate.quote);
    await refresh();
  } catch (e) {
    failedToSave(e);
  }
}

// A run reloads the list once it ends.
const { job, wait, run } = useJob("rates.fetch");
watch(
  () => job.value?.running,
  (running, before) => before && !running && Promise.all([load(), refresh()]),
);
const status = computed(() => {
  const j = job.value;
  if (!j) return "";
  if (j.running) return t("rates.status.running");
  if (!j.last_run_at) return t("rates.status.never");
  if (j.failed) return `${t("rates.status.failed", { when: when(j.last_run_at) })} ${retryText(j)}`;
  return t("rates.status.done", { when: when(j.last_run_at) });
});
</script>

<template>
  <template v-if="source !== null && rates">
    <RouterLink
      :to="{ query: { ...route.query, source: undefined } }"
      class="link back ui-quiet-line"
    >
      ← {{ t("rates.back") }}
    </RouterLink>
    <SourceRates v-model="source" :base="base" />
  </template>
  <template v-else-if="rates">
    <p v-if="rates.currencies.length" class="lead">{{ t("rates.note") }}</p>
    <p class="status">
      <span :class="{ bad: job?.failed && !job.running }">{{ status }}</span>
      <small v-if="wait && !job?.running">{{ t("jobs.wait", { n: wait }) }}</small>
      <UiButton v-else-if="job" variant="quiet" :disabled="job.running" @click="run">
        {{ t("rates.refresh") }}
      </UiButton>
    </p>

    <ul v-if="rates.currencies.length" class="list">
      <li v-for="row in rates.currencies" :key="row.currency">
        <span class="rate">
          1 {{ pairOf(row).unit }} =
          <UiInlineText
            :value="row.rate ? formatRate(row.rate.rate, locale) : ''"
            :edit-value="row.rate?.rate ?? ''"
            :placeholder="t('rates.set')"
            @save="(value) => save(pairOf(row), value)"
          />
          {{ pairOf(row).quote }}
        </span>
        <small v-if="row.rate" class="from">
          {{ rateSource(row.rate, locale) }}
          <template v-if="row.rate.source === 'custom'">
            ·
            <button type="button" class="quiet" @click="remove(row.rate)">
              {{ t("rates.remove") }}
            </button>
          </template>
        </small>
        <small v-else class="from missing">{{ t("rates.none") }}</small>
      </li>
    </ul>
    <p v-else class="note">{{ t("rates.single") }}</p>

    <RouterLink :to="{ query: { ...route.query, source: '' } }" class="link ui-quiet-line">
      {{ t("rates.all") }} →
    </RouterLink>
  </template>
</template>

<style scoped>
.status {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  min-height: var(--control-h);
  margin: 0 0 var(--space-2);
}
.lead {
  max-width: 560px;
  margin: 0 0 var(--space-2);
}
.status,
.from,
.note,
.link {
  color: var(--muted);
  font-size: var(--text-sm);
}
.status .bad,
.from.missing {
  color: var(--danger);
}
.list {
  margin: 0;
  padding: 0;
  list-style: none;
}
.list li {
  display: flex;
  flex-wrap: wrap;
  justify-content: space-between;
  align-items: baseline;
  gap: var(--space-1) var(--space-3);
  padding: var(--space-2) 0;
  border-bottom: 1px solid var(--rule);
}
.list li:last-child {
  border-bottom: 0;
}
.rate {
  display: flex;
  align-items: baseline;
  gap: var(--space-1);
  font-variant-numeric: tabular-nums;
}
.quiet {
  padding: 0;
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.quiet:hover,
.link:hover {
  color: var(--fg);
}
.note {
  margin: 0 0 var(--space-1);
}
.list + .link {
  margin-top: var(--space-3);
}
/* A way on, as UiLink: in the accent, its line under the pointer. */
.link {
  display: inline-block;
  color: var(--accent);
}
.back {
  margin-bottom: var(--space-3);
}
</style>
