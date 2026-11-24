<script setup lang="ts">
import { computed, onMounted, ref, watch } from "vue";
import type { RateSource, SourceRates } from "@/lib/api/types";
import { rateSources, sourceRates } from "@/workspace/rates";
import { store } from "@/workspace/store";
import { formatDay } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { when } from "@/workspace/jobs";
import { failedToLoad } from "@/app/notice";
import { formatRate } from "@/rates/format";
import UiSelect from "@/ui/UiSelect.vue";
import UiTextField from "@/ui/UiTextField.vue";

// Every rate a source has, as it gives them (against its own currency), to
// look at: the workspace's currencies first, found by code or name. The
// source of the base currency unless another is picked, from a list that
// grows with the sources; which one is looked at changes nothing in the
// workspace's sums.
const props = defineProps<{ base: string }>();
const picked = defineModel<string>({ required: true });

const sources = ref<RateSource[]>([]);
const rates = ref<SourceRates | null>(null);
const search = ref("");

onMounted(async () => {
  try {
    sources.value = await rateSources();
  } catch (e) {
    failedToLoad(e);
  }
});

const source = computed({
  get: () =>
    sources.value.find((s) => s.name === picked.value)?.name ??
    sources.value.find((s) => s.home === props.base)?.name ??
    sources.value[0]?.name ??
    "",
  set: (name: string) => {
    picked.value = name;
  },
});

watch(source, async (name) => {
  rates.value = null;
  if (!name) return;
  try {
    rates.value = await sourceRates(name);
  } catch (e) {
    failedToLoad(e);
  }
});

const options = computed(() =>
  sources.value.map((s) => ({ value: s.name, label: t(`rates.name.${s.name}`) })),
);

const yours = computed(
  () => new Set(store.accounts.filter((a) => !a.archived_at).map((a) => a.currency)),
);

// Each row by the currency other than the source's own, with its name.
const rows = computed(() => {
  const r = rates.value;
  if (!r) return [];
  const names = new Intl.DisplayNames([locale.value], { type: "currency" });
  const found = search.value.trim().toLowerCase();
  return r.rates
    .map((rate) => {
      const code = rate.unit === r.home ? rate.quote : rate.unit;
      return { ...rate, code, name: names.of(code) ?? code };
    })
    .filter((row) => !found || `${row.code} ${row.name}`.toLowerCase().includes(found))
    .toSorted((x, y) => Number(yours.value.has(y.code)) - Number(yours.value.has(x.code)));
});
</script>

<template>
  <div>
    <div class="head">
      <span v-if="options.length" class="which">
        <UiSelect v-model="source" :options="options" />
      </span>
      <UiTextField v-model="search" class="search" :placeholder="t('rates.search')" />
    </div>
    <p v-if="rates?.updated_at" class="about">
      {{ t("rates.status.done", { when: when(rates.updated_at) }) }}
    </p>

    <ul v-if="rates" class="list">
      <li v-for="row in rows" :key="row.code" :class="{ yours: yours.has(row.code) }">
        <span class="rate"
          >1 {{ row.unit }} = {{ formatRate(row.rate, locale) }} {{ row.quote }}</span
        >
        <small>
          {{ row.name }}
          <template v-if="row.on !== rates.on">· {{ formatDay(row.on, locale) }}</template>
        </small>
      </li>
      <li v-if="!rows.length" class="empty">
        {{ rates.rates.length ? t("rates.nothing_found") : t("rates.source_empty") }}
      </li>
    </ul>
  </div>
</template>

<style scoped>
.head {
  display: flex;
  flex-wrap: wrap;
  justify-content: space-between;
  align-items: center;
  gap: var(--space-2) var(--space-3);
  margin-bottom: var(--space-3);
}
.which {
  width: 300px;
}
.about {
  margin: 0 0 var(--space-1);
}
.about,
.list small,
.empty {
  color: var(--muted);
  font-size: var(--text-sm);
}
.search {
  max-width: 240px;
}
.list {
  margin: 0;
  padding: 0;
  list-style: none;
}
.list li {
  display: flex;
  justify-content: space-between;
  align-items: baseline;
  gap: var(--space-3);
  padding: var(--space-2) 0;
  border-bottom: 1px solid var(--rule);
}
.list li:last-child {
  border-bottom: 0;
}
.rate {
  font-variant-numeric: tabular-nums;
}
.yours .rate {
  font-weight: 500;
}
.list small {
  text-align: right;
}
</style>
