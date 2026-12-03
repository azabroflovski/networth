<script setup lang="ts">
import { PhPlus, PhX } from "@phosphor-icons/vue";
import { nextTick, ref } from "vue";
import { t } from "@/lib/i18n";
import { isZero } from "@/lib/money";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiMoney from "@/ui/UiMoney.vue";
import type { Line } from "./draft";
import { categoryOptions } from "./options";

// A receipt shared out among categories, as the form's rows: a category and
// its amount on each (the cross under the pointer), then "+ Строка" and what
// is left of the total to share (`left`; negative: shared out more than it).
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
        :code="false"
        :invalid="tried && !line.amount"
        placeholder="0"
      />
      <button
        type="button"
        class="remove"
        v-tip="t('entry.remove_line')"
        :aria-label="t('entry.remove_line')"
        :disabled="lines.length <= 1"
        @click="lines.splice(i, 1)"
      >
        <PhX />
      </button>
    </div>
    <div class="split-foot">
      <button type="button" class="add" @click="addLine">
        <PhPlus />{{ t("entry.add_line") }}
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
/* Rows of the form: the category, the amount on the right, a quiet cross. */
.split-line,
.split-foot {
  display: grid;
  align-items: center;
  gap: var(--space-2);
  min-height: 52px;
  padding: var(--space-1) var(--space-2) var(--space-1) calc(var(--space-2) - 1px);
  border-bottom: 1px solid var(--rule-soft);
}
.split-line {
  grid-template-columns: minmax(0, 1fr) 140px 28px;
}
.remove {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 28px;
  height: 28px;
  border: 0;
  border-radius: 999px;
  background: none;
  color: var(--muted);
  opacity: 0;
  cursor: pointer;
}
.split-line:hover .remove,
.remove:focus-visible {
  opacity: 1;
}
.remove:hover {
  background: var(--tile-hover);
  color: var(--fg);
}
/* One line cannot be taken out: no cross at all. */
.remove:disabled {
  visibility: hidden;
}
.split-foot {
  grid-template-columns: auto minmax(0, 1fr);
  padding-left: var(--space-2);
  padding-right: calc(28px + var(--space-4));
  color: var(--muted);
  font-size: var(--text-meta);
  text-align: right;
}
.add {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  padding: var(--space-1) var(--space-2);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--secondary);
  font: inherit;
  font-size: var(--text);
  cursor: pointer;
}
.add:hover {
  background: var(--tile-hover);
  color: var(--fg);
}
.warn {
  color: var(--danger);
}
</style>
