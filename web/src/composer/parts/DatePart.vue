<script setup lang="ts">
import { computed } from "vue";
import UiDayMenu from "@/ui/UiDayMenu.vue";

// The day of the draft.
const props = defineProps<{ date: string }>();
const emit = defineEmits<{ change: [date: string] }>();

const day = computed({ get: () => props.date, set: (date: string) => emit("change", date) });
</script>

<template>
  <UiDayMenu v-model="day" class="part" />
</template>
