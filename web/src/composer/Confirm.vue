<script setup lang="ts">
import { computed } from "vue";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import UiButton from "@/ui/UiButton.vue";
import UiMoney from "@/ui/UiMoney.vue";
import { balanceLines, signed, whereText } from "./describe";
import { type Draft, accountOf } from "./draft";

// What Enter will record, said before it is: the kind and the money, where
// it goes, and each balance it changes, before and after. Enter (or the
// button) records it; Esc (or "Изменить") goes back to the draft.
// `skippable`: a payment due, which can be skipped this time instead.
const props = defineProps<{ draft: Draft; skippable?: boolean }>();
const emit = defineEmits<{ record: []; edit: []; skip: [] }>();

const account = computed(() => store.accounts.find((a) => a.id === accountOf(props.draft)));
const amount = computed(() => signed(props.draft));
const where = computed(() => whereText(props.draft));
const lines = computed(() => balanceLines(props.draft));
</script>

<template>
  <div class="confirm" role="dialog" :aria-label="t('composer.confirm_title')">
    <p class="confirm-title">
      <span>
        {{ t(`type.${draft.kind}`)
        }}<template v-if="draft.description">: {{ draft.description }}</template>
      </span>
      <UiMoney
        format="full"
        v-if="account && amount"
        :value="amount"
        :currency="account.currency"
        sign="always"
      />
    </p>
    <p class="confirm-where">{{ where }}</p>
    <ul class="confirm-lines">
      <li v-for="line in lines" :key="line.name">
        {{ line.name }}: {{ line.before }} → <strong>{{ line.after }}</strong> {{ line.currency }}
      </li>
    </ul>
    <div class="confirm-actions">
      <span class="confirm-hint">{{ t("composer.confirm_hint") }}</span>
      <UiButton v-if="skippable" variant="quiet" @click="emit('skip')">
        {{ t("composer.skip") }}
      </UiButton>
      <UiButton @click="emit('edit')">{{ t("composer.edit") }}</UiButton>
      <UiButton variant="primary" @click="emit('record')">{{ t("composer.record") }}</UiButton>
    </div>
  </div>
</template>

<style scoped>
.confirm {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
  padding: var(--space-3) var(--space-4);
}
.confirm p {
  margin: 0;
}
.confirm-title {
  display: flex;
  justify-content: space-between;
  gap: var(--space-3);
  font-size: var(--text-lg);
  font-weight: 500;
}
.confirm-where {
  color: var(--muted);
}
.confirm-lines {
  margin: var(--space-2) 0 0;
  padding: 0;
  list-style: none;
  font-size: var(--text-sm);
  font-variant-numeric: tabular-nums;
}
.confirm-lines strong {
  font-weight: 500;
}
.confirm-actions {
  display: flex;
  align-items: center;
  justify-content: flex-end;
  gap: var(--space-2);
  margin-top: var(--space-2);
}
.confirm-hint {
  margin-right: auto;
  color: var(--muted);
  font-size: var(--text-sm);
}
</style>
