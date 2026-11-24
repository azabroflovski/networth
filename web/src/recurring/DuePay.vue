<script setup lang="ts">
import { computed, ref } from "vue";
import type { DuePayment } from "@/lib/api/types";
import { exponentOf } from "@/lib/money";
import { payRecurring, skipRecurring, unskipRecurring } from "@/workspace/recurring";
import { remove } from "@/workspace/transactions";
import { store } from "@/workspace/store";
import { daysBetween, localDate } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { failedToSave, showInfo } from "@/app/notice";
import { categoryName } from "@/transactions/options";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiDayMenu from "@/ui/UiDayMenu.vue";
import { dueTitle } from "./targets";

// A payment due, paid from a small card: what and where, the day and the
// amount (both changeable first; Enter pays), or skipped this time; both
// with a moment to take it back. `done` when it is paid or skipped. Opened
// by a chip of the payments due, or from a recurring payment's row.
const props = defineProps<{ due: DuePayment }>();
const emit = defineEmits<{ done: [] }>();

const account = (id?: string | null) => store.accounts.find((a) => a.id === id)?.name;
const r = props.due.recurring;
const where = [
  account(r.account_id),
  r.type === "transfer" ? `→ ${account(r.to_account_id)}` : categoryName(r.category_id ?? null),
]
  .filter(Boolean)
  .join(" · ");

// The day it is recorded on: as the server would put it (the payment's day
// if it has passed, else today), changeable; not after today.
const today = localDate();
// "Просрочен на 5 дней", the days said in the language's own forms.
const late = computed(() => {
  const days = daysBetween(props.due.due_on, today);
  if (days <= 0) return "";
  const unit = new Intl.NumberFormat(locale.value, {
    style: "unit",
    unit: "day",
    unitDisplay: "long",
  });
  return t("due.overdue_by", { days: unit.format(days) });
});
const day = ref(props.due.due_on < today ? props.due.due_on : today);

const amount = ref<string | null>(r.amount ?? null);
const busy = ref(false);

async function pay() {
  if (!amount.value || busy.value) return;
  busy.value = true;
  try {
    const tx = await payRecurring(props.due, {
      ...(amount.value !== r.amount ? { amount: amount.value } : {}),
      occurred_on: day.value,
    });
    emit("done");
    showInfo(t("due.paid", { title: dueTitle(props.due) }), {
      label: t("toast.undo"),
      run: () => remove(tx).catch(failedToSave),
    });
  } catch (e) {
    failedToSave(e);
  } finally {
    busy.value = false;
  }
}

async function skip() {
  busy.value = true;
  const due = props.due;
  try {
    await skipRecurring(due);
    emit("done");
    showInfo(t("due.skipped", { title: dueTitle(due) }), {
      label: t("toast.undo"),
      run: () => unskipRecurring(due.recurring, due.due_on).catch(failedToSave),
    });
  } catch (e) {
    failedToSave(e);
  } finally {
    busy.value = false;
  }
}
</script>

<template>
  <div class="due-card">
    <p class="due-card-title">{{ dueTitle(due) }}</p>
    <!-- Why the chip had a red dot: for how long (the date is below). -->
    <p v-if="late" class="due-card-late"><span class="due-late" />{{ late }}</p>
    <p class="due-card-where">
      {{ where }} ·
      <UiDayMenu v-model="day" :also="[due.due_on]" :max="today" class="due-card-day" />
    </p>
    <UiAmountField
      v-model="amount"
      :exponent="exponentOf(r.currency)"
      :currency="r.currency"
      @keydown.enter="pay"
    />
    <div class="due-card-actions">
      <UiButton variant="quiet" :disabled="busy" @click="skip">{{ t("composer.skip") }}</UiButton>
      <UiButton variant="primary" :disabled="busy || !amount" @click="pay">
        {{ t("due.pay") }}
      </UiButton>
    </div>
  </div>
</template>

<style>
/* Unscoped: the card is portalled to body; .due-pop is the popover that
   holds it. */
.due-pop {
  z-index: 30;
}
.due-card {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
  width: 300px;
  padding: var(--space-3) var(--space-4);
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  box-shadow: var(--surface-shadow);
}
.due-card p {
  margin: 0;
}
.due-card-title {
  font-weight: 500;
}
/* The red dot of an overdue payment, on its chip and in its card. */
.due-late {
  flex: none;
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: var(--danger);
}
.due-card-late {
  display: flex;
  align-items: center;
  gap: var(--space-1);
  margin-top: calc(-1 * var(--space-1)) !important;
  color: var(--danger);
  font-size: var(--text-sm);
}
.due-card-where {
  color: var(--muted);
  font-size: var(--text-sm);
}
.due-card-actions {
  display: flex;
  justify-content: flex-end;
  gap: var(--space-2);
}
</style>
