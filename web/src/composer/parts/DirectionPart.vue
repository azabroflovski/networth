<script setup lang="ts">
import { computed } from "vue";
import { debtText } from "@/composer/describe";
import { PhCaretDown } from "@phosphor-icons/vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";

// Which way money went with the person, said as what it is by their
// balance: "Дать в долг" or "Вернуть долг", "Взять в долг" or "Получить
// долг назад".
const props = defineProps<{
  direction: "to" | "from";
  personId: string | null;
  accountId: string | null;
}>();
const emit = defineEmits<{ change: [direction: "to" | "from"] }>();

const items = computed<MenuItem[]>(() =>
  (["to", "from"] as const).map((direction) => ({
    label: debtText(props.personId, direction, props.accountId),
    checked: direction === props.direction,
    select: () => emit("change", direction),
  })),
);
</script>

<template>
  <UiMenu :items="items">
    <template #trigger>
      <button type="button" class="part">
        {{ debtText(personId, direction, accountId) }}<PhCaretDown class="caret" />
      </button>
    </template>
  </UiMenu>
</template>
