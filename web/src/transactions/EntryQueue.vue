<script setup lang="ts">
import { PhX } from "@phosphor-icons/vue";
import { formatDay } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import UiButton from "@/ui/UiButton.vue";
import UiMoney from "@/ui/UiMoney.vue";
import type { Queued } from "./useEntryQueue";

// The operations waiting under the entry form to be sent together, each
// with its error after a failed send; any can be taken out.
const queue = defineModel<Queued[]>({ required: true });
</script>

<template>
  <div class="queue">
    <div
      v-for="(item, i) in queue"
      :key="item.input.idempotency_key"
      class="queued"
      :class="{ failed: item.error }"
    >
      <span class="text">{{ item.title }}</span>
      <span class="text muted">{{ item.target }}</span>
      <span class="text muted">{{ formatDay(item.input.occurred_on ?? "", locale) }}</span>
      <span class="money" :class="{ income: item.input.type === 'income' }">
        <UiMoney
          format="full"
          :value="item.amount"
          :currency="item.currency"
          :sign="item.input.type === 'income' ? 'always' : 'auto'"
        />
      </span>
      <UiButton
        icon
        v-tip="t('entry.unqueue')"
        :aria-label="t('entry.unqueue')"
        @click="queue.splice(i, 1)"
      >
        <PhX />
      </UiButton>
      <span v-if="item.error" class="queued-error">{{ item.error }}</span>
    </div>
  </div>
</template>

<style scoped>
.queue {
  display: flex;
  flex-direction: column;
  gap: 2px;
  padding-top: var(--space-3);
  border-top: 1px solid var(--rule);
}
.queued {
  display: grid;
  grid-template-columns: minmax(0, 1.4fr) minmax(0, 1fr) 110px 150px 26px;
  gap: var(--space-2);
  align-items: center;
  padding: var(--space-1) var(--space-2);
  border-radius: var(--radius);
  background: var(--hover);
}
.text {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.muted {
  color: var(--muted);
}
.money {
  text-align: right;
  font-weight: 500;
}
.money.income {
  color: var(--income);
}
.queued-error {
  grid-column: 1 / -1;
  color: var(--danger);
  font-size: var(--text-sm);
}
</style>
