<script setup lang="ts">
import { t } from "@/i18n";
import UiPageHeader from "@/ui/UiPageHeader.vue";
</script>

<template>
  <UiPageHeader>{{ t("nav.report") }}</UiPageHeader>
  <p class="muted">{{ t("page.not_ready") }}</p>
</template>

<style scoped>
.muted {
  color: var(--muted);
}
</style>
