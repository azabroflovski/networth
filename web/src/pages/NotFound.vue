<script setup lang="ts">
import { t } from "@/lib/i18n";
import NotFoundPlace from "@/app/NotFoundPlace.vue";
import UiPageHeader from "@/ui/UiPageHeader.vue";
</script>

<template>
  <UiPageHeader>{{ t("not_found.title") }}</UiPageHeader>
  <NotFoundPlace :title="t('not_found.page')" />
</template>
