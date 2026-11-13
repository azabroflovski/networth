<script setup lang="ts">
import { PhDotsThree, PhPencilSimple, PhTrash } from "@phosphor-icons/vue";
import { exponentOf } from "@/data";
import { t } from "@/i18n";
import UiMenu from "@/ui/UiMenu.vue";
import UiMoney from "@/ui/UiMoney.vue";

// One thing added on the welcome screen: what it is, a line of how, its
// amount, and its ⋯ (change, remove), as rows in the app have. `problem`
// says what keeps it from being made.
defineProps<{
  title: string;
  detail?: string;
  amount?: string | null;
  currency?: string;
  problem?: string;
}>();
const emit = defineEmits<{ edit: []; remove: [] }>();
</script>

<template>
  <div class="row">
    <span class="what">
      <span class="title">{{ title }}</span>
      <span v-if="detail" class="detail">{{ detail }}</span>
      <span v-if="problem" class="problem">{{ problem }}</span>
    </span>
    <UiMoney
      v-if="amount != null && currency"
      class="amount"
      :value="amount"
      :currency="currency"
      :exponent="exponentOf(currency)"
    />
    <span v-else class="amount" />
    <UiMenu
      :items="[
        { label: t('edit.open'), icon: PhPencilSimple, select: () => emit('edit') },
        { label: t('edit.delete'), icon: PhTrash, danger: true, select: () => emit('remove') },
      ]"
      align="end"
      class="row-menu"
      :aria-label="t('row.actions')"
    >
      <PhDotsThree :size="18" weight="bold" />
    </UiMenu>
  </div>
</template>

<style scoped>
.row {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto 26px;
  gap: var(--space-3);
  align-items: center;
  padding: var(--space-2) 0;
  border-bottom: 1px solid var(--rule);
}
.row:last-child {
  border-bottom: 0;
}
.what {
  display: flex;
  flex-direction: column;
  min-width: 0;
}
.title {
  font-weight: 500;
}
.detail {
  color: var(--muted);
  font-size: var(--text-sm);
}
.problem {
  color: var(--danger);
  font-size: var(--text-sm);
}
/* The menu trigger is rendered by UiMenu, out of this component's scope. */
.row :deep(.row-menu) {
  display: inline-grid;
  place-items: center;
  width: 26px;
  height: 26px;
  border-radius: var(--radius);
  color: var(--muted);
}
.row :deep(.row-menu:hover),
.row :deep(.row-menu[data-state="open"]) {
  color: var(--fg);
  background: var(--hover);
}
</style>
