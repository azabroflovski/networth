<script setup lang="ts">
import { computed } from "vue";
import { LANGUAGES, type Locale, locale, t } from "@/lib/i18n";
import { MONEY_FORMATS, type MoneyFormat } from "@/lib/money";
import { money, moneyFormat } from "@/lib/money/show";
import { setLanguage, setMoneyFormat } from "@/app/session";
import { DENSITIES, type Density, THEMES, type Theme, density, theme } from "@/app/theme";
import UiInlineCombobox from "@/ui/UiInlineCombobox.vue";

// The theme and the density are this device's, kept in the browser; the
// language and how amounts show are the account's. Each format is shown by
// an example.
const themes = computed(() =>
  THEMES.map((value) => ({
    value,
    label: t(`appearance.theme.${value}`),
  })),
);
const densities = computed(() =>
  DENSITIES.map((value) => ({ value, label: t(`appearance.density.${value}`) })),
);
const formats = computed(() =>
  MONEY_FORMATS.map((value) => ({
    value,
    label: `${t(`appearance.money.${value}`)} — ${money("57203512", "UZS", { format: value, code: false })}`,
  })),
);
</script>

<template>
  <dl class="fields">
    <dt>{{ t("appearance.theme") }}</dt>
    <dd>
      <UiInlineCombobox
        :value="theme"
        :options="themes"
        @save="(value) => (theme = value as Theme)"
      />
    </dd>
    <dt>{{ t("appearance.density") }}</dt>
    <dd>
      <UiInlineCombobox
        :value="density"
        :options="densities"
        @save="(value) => (density = value as Density)"
      />
    </dd>
    <dt>{{ t("profile.language") }}</dt>
    <dd>
      <UiInlineCombobox
        :value="locale"
        :options="LANGUAGES"
        @save="(value) => setLanguage(value as Locale)"
      />
    </dd>
    <dt>{{ t("appearance.money") }}</dt>
    <dd>
      <UiInlineCombobox
        :value="moneyFormat"
        :options="formats"
        @save="(value) => setMoneyFormat(value as MoneyFormat)"
      />
    </dd>
  </dl>
  <p class="hint">{{ t("appearance.hint") }}</p>
</template>

<style scoped>
.fields {
  display: grid;
  grid-template-columns: 180px minmax(0, 360px);
  gap: var(--space-3) var(--space-4);
  align-items: center;
  margin: 0;
}
dt,
.hint {
  color: var(--muted);
}
dd {
  margin: 0;
}
.hint {
  margin: var(--space-5) 0 0;
  font-size: var(--text-sm);
}
</style>
