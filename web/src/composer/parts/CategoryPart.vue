<script setup lang="ts">
import { computed } from "vue";
import { t } from "@/lib/i18n";
import { categoryName, categoryOptions } from "@/transactions/options";
import UiInlineCombobox from "@/ui/UiInlineCombobox.vue";

// The category, of the draft's kind; it reads by its own name, not with its
// parent's.
const props = defineProps<{
  kind: "expense" | "income";
  categoryId: string | null;
  disabled?: boolean;
}>();
const emit = defineEmits<{ change: [categoryId: string] }>();

const options = computed(() =>
  categoryOptions(props.kind).map((o) => ({ ...o, chip: categoryName(o.value) ?? o.label })),
);
</script>

<template>
  <span class="part" :class="{ fixed: disabled }">
    <UiInlineCombobox
      bare
      :disabled="disabled"
      :value="categoryId"
      :options="options"
      :placeholder="t('entry.category')"
      @save="emit('change', $event)"
    />
  </span>
</template>
