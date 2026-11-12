<script setup lang="ts">
import { ref } from "vue";
import { locale, t } from "@/i18n";

const status = ref<number | "unavailable" | null>(null);

fetch("/api/currencies")
  .then((r) => (status.value = r.status))
  .catch(() => (status.value = "unavailable"));
</script>

<template>
  <p v-if="status === 200">{{ t("api.ok") }}</p>
  <p v-else-if="status === 'unavailable'">{{ t("api.unavailable") }}</p>
  <p v-else-if="status !== null">{{ t("api.status", { status }) }}</p>
  <button type="button" @click="locale = locale === 'ru' ? 'en' : 'ru'">
    {{ t("locale.switch") }}
  </button>
</template>
