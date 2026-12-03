<script setup lang="ts">
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from "reka-ui";
import { computed } from "vue";
import type { Rate, Total } from "@/lib/api/types";
import { locale, t } from "@/lib/i18n";
import { moneyExact } from "@/lib/money/show";
import { formatDay } from "@/lib/dates";
import { rateLine, rateSource } from "./describe";
import { formatRate } from "./format";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import UiMoney from "@/ui/UiMoney.vue";

// Money in several currencies estimated in one: "≈ −555 428 UZS". A click
// shows how it was counted: a line per currency, its amount as it is, the
// rate it was multiplied (or divided) by, what it came to; the total. Whose
// rates they are is said only when it tells something: your own rate, a
// rate older than the day counted (`on`), several sources (each by its
// line). Without `parts` (a report counted by many days) the rates instead.
// With `options`, its currency code is a menu to show it in another.
type Estimated = Pick<Total, "amount" | "currency" | "rates"> &
  Partial<Pick<Total, "missing" | "parts">>;
const props = defineProps<{
  total: Estimated;
  options?: string[];
  note?: string;
  on?: string;
}>();
const emit = defineEmits<{ in: [currency: string] }>();

// A part becomes the other currency times the rate, or divided by it.
const byRate = (currency: string, rate: Rate) =>
  `${rate.unit === currency ? "×" : "÷"} ${formatRate(rate.rate, locale.value)}`;

// Whose rates: by a line when the parts' are of several sources or days;
// under the total, once, when it tells something (your own rate, a rate
// older than the day counted); day by day, the note.
const sources = computed(() => [
  ...new Set(
    (props.total.parts ?? []).flatMap((p) => (p.rate ? [`${p.rate.source} ${p.rate.on}`] : [])),
  ),
]);
const telling = (rate: Rate) => rate.source === "custom" || (!!props.on && rate.on < props.on);
const footer = computed(() => {
  const rate = (props.total.parts ?? []).find((p) => p.rate)?.rate;
  if (sources.value.length === 1 && rate && telling(rate))
    return t(`estimate.by.${rate.source}`, { date: formatDay(rate.on, locale.value) });
  return props.note ?? "";
});
const switching = computed(() => (props.options?.length ?? 0) > 1);
const menu = computed<MenuItem[]>(() => [
  { heading: t("total.in") },
  ...(props.options ?? []).map((code) => ({
    label: code,
    checked: code === props.total.currency,
    select: () => emit("in", code),
  })),
]);
const missing = computed(() =>
  props.total.missing?.length ? t("total.missing", { codes: props.total.missing.join(", ") }) : "",
);
</script>

<template>
  <span class="estimate">
    <PopoverRoot>
      <PopoverTrigger class="figure ui-hover-fill">
        <span class="approx">≈</span>
        <UiMoney :value="total.amount" :currency="total.currency" :code="!switching" whole />
      </PopoverTrigger>
      <PopoverPortal>
        <PopoverContent class="ui-estimate" side="bottom" align="center" :side-offset="6">
          <div v-if="total.parts?.length" class="ui-estimate-sum">
            <div v-for="part in total.parts" :key="part.currency" class="ui-estimate-line">
              <span>
                {{ moneyExact(part.amount, part.currency) }}
                <span v-if="part.rate" class="ui-estimate-quiet">
                  {{ byRate(part.currency, part.rate) }}
                  <template v-if="sources.length > 1">
                    · {{ rateSource(part.rate, locale) }}
                  </template>
                </span>
              </span>
              <span v-if="part.converted === null" class="ui-estimate-missing">
                {{ t("estimate.no_rate") }}
              </span>
              <span v-else class="ui-estimate-figure">
                {{ part.currency === total.currency ? "" : "≈ "
                }}{{ moneyExact(part.converted, total.currency) }}
              </span>
            </div>
            <div class="ui-estimate-line ui-estimate-total">
              <span>{{ t("estimate.total") }}</span>
              <span class="ui-estimate-figure"
                >≈ {{ moneyExact(total.amount, total.currency) }}</span
              >
            </div>
          </div>
          <ul v-else-if="total.rates.length">
            <li v-for="rate in total.rates" :key="`${rate.unit}${rate.quote}`">
              {{ rateLine(rate, locale) }}
            </li>
          </ul>
          <p v-if="missing && !total.parts?.length" class="ui-estimate-missing">{{ missing }}</p>
          <p class="ui-estimate-foot">
            <span v-if="footer">{{ footer }}</span>
            <RouterLink :to="{ query: { settings: 'rates' } }" class="ui-estimate-link">
              {{ t("total.rates_link") }} →
            </RouterLink>
          </p>
        </PopoverContent>
      </PopoverPortal>
    </PopoverRoot>
    <UiMenu v-if="switching" :items="menu" trigger="text" caret class="code">
      {{ total.currency }}
    </UiMenu>
    <small v-if="missing" class="missing">{{ missing }}</small>
  </span>
</template>

<style scoped>
/* The mark of an estimate, a space apart from the figure. */
.approx {
  margin-right: 0.25em;
}
.estimate {
  display: inline-flex;
  flex-wrap: wrap;
  align-items: baseline;
  gap: 0 var(--space-2);
}
/* Its look is ui-hover-fill's: only the text is set here. */
.figure {
  color: inherit;
  font: inherit;
}
/* The currency code beside the figure, as a menu: quiet like a code. */
.code {
  margin-left: -0.15em;
  color: var(--muted);
  font-size: 0.85em;
}
.missing {
  color: var(--danger);
  font-size: var(--text-sm);
}
</style>

<style>
/* Unscoped: the explanation is portalled to body; it reads from the left
   wherever it was opened (the home page's heading is centred). As the
   feed's month card: a line per currency, what it was on the left (its rate
   quieter), what it came to on the right; the total under a faint line;
   quietly whose rates, and the way to them. */
.ui-estimate {
  z-index: 30;
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
  min-width: 260px;
  max-width: 440px;
  padding: var(--space-3);
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  font-size: var(--text);
  text-align: left;
  box-shadow: var(--surface-shadow);
}
.ui-estimate p,
.ui-estimate ul {
  margin: 0;
}
.ui-estimate ul {
  padding: 0;
  list-style: none;
  font-variant-numeric: tabular-nums;
}
.ui-estimate-sum {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
  font-variant-numeric: tabular-nums;
}
.ui-estimate-line {
  display: flex;
  justify-content: space-between;
  align-items: baseline;
  gap: var(--space-4);
  white-space: nowrap;
}
.ui-estimate-figure {
  font-weight: 500;
}
.ui-estimate-total {
  margin-top: var(--space-1);
  padding-top: var(--space-2);
  border-top: 1px solid var(--rule-soft);
  color: var(--secondary);
}
.ui-estimate-total .ui-estimate-figure {
  color: var(--fg);
}
.ui-estimate-quiet {
  color: var(--muted);
}
.ui-estimate-missing {
  color: var(--danger);
}
/* Whose rates, and under it the way to them. */
.ui-estimate-foot {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 2px;
  color: var(--muted);
  font-size: var(--text-meta);
}
.ui-estimate-link {
  color: var(--secondary);
  text-decoration: none;
}
.ui-estimate-link:hover {
  color: var(--fg);
}
</style>
