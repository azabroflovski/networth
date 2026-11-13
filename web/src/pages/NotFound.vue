<script setup lang="ts">
import { RouterLink } from "vue-router";
import { t } from "@/i18n";
import UiPageHeader from "@/ui/UiPageHeader.vue";
</script>

<template>
  <UiPageHeader>{{ t("not_found.title") }}</UiPageHeader>
  <p class="muted">
    {{ t("not_found.text") }}
    <RouterLink :to="{ name: 'operations' }">{{ t("not_found.back") }}</RouterLink>
  </p>
</template>

<style scoped>
.muted {
  color: var(--muted);
}
a {
  color: var(--accent);
}
</style>
