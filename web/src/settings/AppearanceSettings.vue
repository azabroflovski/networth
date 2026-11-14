<script setup lang="ts">
import { computed } from "vue";
import { LANGUAGES, type Locale, locale, t } from "@/i18n";
import { setLanguage } from "@/session";
import { THEMES, type Theme, theme } from "@/theme";
import UiInlineCombobox from "@/ui/UiInlineCombobox.vue";

// The theme is this device's, kept in the browser; the language is the account's.
const themes = computed(() =>
  THEMES.map((value) => ({
    value,
    label: t(`appearance.theme.${value}`),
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
    <dt>{{ t("profile.language") }}</dt>
    <dd>
      <UiInlineCombobox
        :value="locale"
        :options="LANGUAGES"
        @save="(value) => setLanguage(value as Locale)"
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
