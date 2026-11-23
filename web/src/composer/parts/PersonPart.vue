<script setup lang="ts">
import { computed } from "vue";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import UiInlineCombobox from "@/ui/UiInlineCombobox.vue";

// The person money went to or came from; marked while there is none.
defineProps<{ personId: string | null; missing?: boolean }>();
const emit = defineEmits<{ change: [personId: string] }>();

const options = computed(() => store.people.map((p) => ({ value: p.id, label: p.name })));
</script>

<template>
  <span class="part" :class="{ missing }">
    <UiInlineCombobox
      bare
      :value="personId"
      :options="options"
      :placeholder="t('transaction.fact.person')"
      @save="emit('change', $event)"
    />
  </span>
</template>
