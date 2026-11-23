<script setup lang="ts">
import { PhPlus, PhX } from "@phosphor-icons/vue";
import { nextTick, ref } from "vue";
import { t } from "@/lib/i18n";
import { isZero } from "@/lib/money";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiMoney from "@/ui/UiMoney.vue";
import type { Line } from "./draft";
import { categoryOptions } from "./options";

// A receipt shared out among categories: a line each, and what is left of
// the total to share (`left`; negative: shared out more than it).
const props = defineProps<{
  kind: "expense" | "income";
  exponent: number;
  currency: string | undefined;
  left: string | null;
  tried: boolean;
}>();
const lines = defineModel<Line[]>({ required: true });
const root = ref<HTMLElement>();

// The amount of the newest line, to type at once.
async function focusLast() {
  await nextTick();
  const inputs = root.value?.querySelectorAll<HTMLInputElement>(".split-line input");
  inputs?.[inputs.length - 2]?.focus();
}

// A new line gets what is left to share out.
function addLine() {
  const rest = props.left && !isZero(props.left) && !props.left.startsWith("-") ? props.left : null;
  lines.value.push({ categoryId: null, amount: rest });
  focusLast();
}

defineExpose({ focusLast });
</script>

<template>
  <div ref="root" class="split">
    <div v-for="(line, i) in lines" :key="i" class="split-line">
      <UiCombobox
        v-model="line.categoryId"
        :options="categoryOptions(kind)"
        :placeholder="t('entry.category')"
        :none="t('transaction.no_category')"
      />
      <UiAmountField
        v-model="line.amount"
        :exponent="exponent"
        :currency="currency"
        :invalid="tried && !line.amount"
        placeholder="0"
      />
      <UiButton
        icon
        v-tip="t('entry.remove_line')"
        :aria-label="t('entry.remove_line')"
        :disabled="lines.length <= 1"
        @click="lines.splice(i, 1)"
      >
        <PhX />
      </UiButton>
    </div>
    <div class="split-foot">
      <button type="button" class="add" @click="addLine">
        <PhPlus /> {{ t("entry.add_line") }}
      </button>
      <span v-if="left !== null" :class="{ warn: !isZero(left) }">
        <template v-if="isZero(left)">{{ t("entry.shared") }}</template>
        <template v-else>
          {{ left.startsWith("-") ? t("entry.over") : t("entry.left") }}
          <UiMoney format="full" :value="left.replace('-', '')" :currency="currency ?? ''" />
        </template>
      </span>
    </div>
  </div>
</template>

<style scoped>
/* Under the category's column: the lines share out the amount beside them. */
.split {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
  padding-left: calc(var(--amount-w) + var(--space-3));
}
.split-line {
  display: grid;
  grid-template-columns: minmax(0, 1fr) 160px 26px;
  gap: var(--space-2);
  align-items: center;
}
/* The last line's × is gone, not greyed: one line cannot be taken out. */
.split-line .icon:disabled {
  visibility: hidden;
}
.split-foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding-right: calc(26px + var(--space-2));
  color: var(--muted);
  font-size: var(--text-sm);
}
.add {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  margin-left: calc(-1 * var(--space-2));
  padding: 2px var(--space-2);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  font: inherit;
  cursor: pointer;
}
.add:hover {
  color: var(--fg);
  background: var(--hover);
}
.warn {
  color: var(--danger);
}
@media (max-width: 640px) {
  .split {
    padding-left: 0;
  }
}
</style>
