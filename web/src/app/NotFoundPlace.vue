<script setup lang="ts">
import { RouterLink } from "vue-router";
import { t } from "@/lib/i18n";
import UiButton from "@/ui/UiButton.vue";
import UiEmpty from "@/ui/UiEmpty.vue";

// A page or a thing that is not here (deleted, or a wrong link): said once,
// with the way back.
defineProps<{ title: string }>();
</script>

<template>
  <UiEmpty :title="title" :text="t('not_found.text')">
    <RouterLink :to="{ name: 'transactions' }" custom v-slot="{ navigate }">
      <UiButton variant="primary" @click="navigate">{{ t("not_found.back") }}</UiButton>
    </RouterLink>
  </UiEmpty>
</template>
