<script setup lang="ts">
import { computed, nextTick, onMounted, ref, watch } from "vue";
import type { Account } from "@/lib/api/types";
import { exponentOf } from "@/lib/money";
import { setBalance } from "@/workspace/accounts";
import { example, t } from "@/lib/i18n";
import { negate, toDecimal, toMinor } from "@/lib/money";
import { moneyExact } from "@/lib/money/show";
import { failedToSave } from "@/ui/notice";
import { categoryOptions } from "@/transactions/options";
import { LIABILITY_TYPES } from "@/transactions/rows";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiTextField from "@/ui/UiTextField.vue";

// The card under a balance: the balance now and a new one. The change is
// said in words and where the difference went is asked: unknown (a plain
// correction, out of reports) or an expense or income in a category.
const props = defineProps<{ account: Account }>();
const emit = defineEmits<{ done: [] }>();

const liability = computed(() => LIABILITY_TYPES.has(props.account.type));
// The API speaks in the natural sign of the account; debts are shown negative.
const shown = (amount: string) => (liability.value ? negate(amount) : amount);
const exponent = computed(() => exponentOf(props.account.currency));
const exact = (amount: string) => moneyExact(amount, props.account.currency);

const current = computed(() => shown(props.account.balance));
const wanted = ref<string | null>(null);
const known = ref(false);
const categoryId = ref<string | null>(null);
const description = ref("");
const descriptionExample = example("balance");
const saving = ref(false);
const card = ref<HTMLElement>();

const difference = computed(() =>
  wanted.value === null
    ? 0n
    : toMinor(wanted.value, exponent.value) - toMinor(current.value, exponent.value),
);
const kind = computed(() =>
  difference.value === 0n ? null : difference.value < 0n ? "expense" : "income",
);
const gap = computed(() => {
  const d = difference.value;
  return exact(toDecimal(d < 0n ? -d : d, exponent.value));
});
// A category of the other kind cannot take the difference.
watch(kind, () => (categoryId.value = null));

// "It was an expense" asks for the category at once: its list open, typing
// searches it.
watch(known, async (now) => {
  if (!now) return;
  await nextTick();
  card.value?.querySelector<HTMLInputElement>(".balance-known input")?.focus();
});

// An expense or income is posted only with its category chosen.
const posting = computed(() => (kind.value && known.value && categoryId.value ? kind.value : null));
const action = computed(() => {
  if (posting.value === "expense") return t("balance.record_expense");
  if (posting.value === "income") return t("balance.record_income");
  return t("balance.change");
});

async function save() {
  if (!kind.value || wanted.value === null || saving.value) return;
  saving.value = true;
  try {
    await setBalance(props.account.id, {
      balance: shown(wanted.value),
      ...(description.value.trim() ? { note: description.value.trim() } : {}),
      ...(posting.value ? { category_id: categoryId.value! } : {}),
    });
    emit("done");
  } catch (error) {
    failedToSave(error);
  } finally {
    saving.value = false;
  }
}

onMounted(async () => {
  await nextTick();
  card.value?.querySelector<HTMLInputElement>("input.balance-new")?.focus();
});
</script>

<template>
  <form ref="card" class="balance-card" @submit.prevent="save">
    <p class="balance-title">{{ t("balance.title") }}</p>
    <div class="balance-grid">
      <span class="balance-label">{{ t("balance.now") }}</span>
      <span class="balance-value">{{ exact(current) }}</span>

      <span class="balance-label">{{ t("balance.new") }}</span>
      <UiAmountField
        v-model="wanted"
        class="balance-new"
        :exponent="exponent"
        :currency="account.currency"
      />
    </div>

    <template v-if="kind">
      <p>
        {{ t(kind === "expense" ? "balance.down" : "balance.up", { amount: gap }) }}
        {{ t(kind === "expense" ? "balance.where_to" : "balance.where_from") }}
      </p>

      <div class="balance-ways" role="radiogroup">
        <label class="balance-way">
          <input v-model="known" type="radio" :value="false" />
          <span>{{ t("balance.unknown") }}</span>
        </label>
        <label class="balance-way">
          <input v-model="known" type="radio" :value="true" />
          <span class="balance-known">
            {{ t(kind === "expense" ? "balance.was_expense" : "balance.was_income") }}
            <UiCombobox
              v-if="known"
              v-model="categoryId"
              default-open
              :options="categoryOptions(kind)"
              :placeholder="t('balance.category')"
            />
          </span>
        </label>
      </div>

      <UiTextField
        v-model="description"
        maxlength="500"
        :placeholder="t('balance.description', { example: descriptionExample })"
      />
    </template>

    <UiButton
      type="submit"
      variant="primary"
      class="balance-save"
      :disabled="saving || !kind || (known && !categoryId)"
    >
      {{ action }}
    </UiButton>
  </form>
</template>

<style>
/* Unscoped: the card is portalled to body; .balance-pop is the popover that
   holds it. Looks like the card of a due payment. */
.balance-pop {
  z-index: 30;
}
.balance-card {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
  width: 400px;
  max-width: calc(100vw - 2 * var(--space-4));
  padding: var(--space-4);
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  font-size: var(--text);
  font-weight: 400;
  box-shadow: var(--surface-shadow);
}
.balance-card p {
  margin: 0;
}
.balance-title {
  font-weight: 500;
}
/* The balance now and the new one, their amounts in one column on the
   right: compared at a glance. */
.balance-grid {
  display: grid;
  grid-template-columns: 1fr 165px;
  align-items: center;
  gap: var(--space-2) var(--space-3);
}
.balance-grid > .group {
  width: 100%;
}
.balance-label {
  color: var(--muted);
  white-space: nowrap;
}
.balance-value {
  text-align: right;
  font-variant-numeric: tabular-nums;
}
.balance-ways {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}
.balance-way {
  display: flex;
  gap: var(--space-2);
  align-items: flex-start;
  cursor: pointer;
}
.balance-way input {
  margin-top: 4px;
}
.balance-known {
  display: flex;
  flex: 1;
  flex-direction: column;
  gap: var(--space-1);
}
.balance-save {
  align-self: flex-end;
}
</style>
