<script setup lang="ts">
import { computed } from "vue";
import { type Kind, KINDS } from "@/composer/draft";
import { t } from "@/lib/i18n";
import { PhCaretDown } from "@phosphor-icons/vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";

// The kind of the draft, changed from a menu; fixed while `disabled`.
const props = defineProps<{ kind: Kind; disabled?: boolean }>();
const emit = defineEmits<{ change: [kind: Kind] }>();

const items = computed<MenuItem[]>(() =>
  KINDS.map((kind) => ({
    label: t(`type.${kind}`),
    checked: kind === props.kind,
    select: () => emit("change", kind),
  })),
);
</script>

<template>
  <span v-if="disabled" class="part fixed">{{ t(`type.${kind}`) }}</span>
  <UiMenu v-else :items="items">
    <template #trigger>
      <button type="button" class="part">
        {{ t(`type.${kind}`) }}<PhCaretDown class="caret" />
      </button>
    </template>
  </UiMenu>
</template>
