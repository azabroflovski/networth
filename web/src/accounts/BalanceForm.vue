<script setup lang="ts">
import { computed, nextTick, onMounted, ref, watch } from "vue";
import type { Account } from "@/lib/api/types";
import { exponentOf, negate, toDecimal, toMinor } from "@/lib/money";
import { setBalance } from "@/workspace/accounts";
import { example, t } from "@/lib/i18n";
import { moneyExact } from "@/lib/money/show";
import { failedToSave } from "@/app/notice";
import { categoryOptions } from "@/transactions/options";
import { LIABILITY_TYPES } from "@/transactions/rows";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiForm from "@/ui/UiForm.vue";
import UiRadio from "@/ui/UiRadio.vue";
import UiTextField from "@/ui/UiTextField.vue";

// The balance page's form: the new balance, large, what it was and the
// difference under it; then how
// to record the difference: a correction of the balance alone (out of
// reports) or an expense or income in a category.
const props = defineProps<{ account: Account }>();
const emit = defineEmits<{ done: [] }>();

const liability = computed(() => LIABILITY_TYPES.has(props.account.type));
// The API speaks in the natural sign of the account; debts are shown negative.
const shown = (amount: string) => (liability.value ? negate(amount) : amount);
const exponent = computed(() => exponentOf(props.account.currency));
const exact = (amount: string) => moneyExact(amount, props.account.currency);

const current = computed(() => shown(props.account.balance));
const wanted = ref<string | null>(current.value);
const way = ref<"adjust" | "post">("adjust");
const categoryId = ref<string | null>(null);
const description = ref("");
const descriptionExample = example("balance");
const saving = ref(false);
const body = ref<HTMLElement>();

const difference = computed(() =>
  wanted.value === null
    ? 0n
    : toMinor(wanted.value, exponent.value) - toMinor(current.value, exponent.value),
);
const kind = computed(() =>
  difference.value === 0n ? null : difference.value < 0n ? "expense" : "income",
);
// Signed, as the balance moves: "−1 200 ₽", "+500 ₽".
const change = computed(() => {
  const d = difference.value;
  const amount = exact(toDecimal(d < 0n ? -d : d, exponent.value));
  return d < 0n ? `−${amount}` : `+${amount}`;
});
// A category of the other kind cannot take the difference.
watch(kind, () => (categoryId.value = null));

// Recording it as an expense asks for the category at once: its list open,
// typing searches it.
watch(way, async (now) => {
  if (now !== "post") return;
  await nextTick();
  body.value?.querySelector<HTMLInputElement>(".balance-category input")?.focus();
});

// An expense or income is posted only with its category chosen.
const posting = computed(() =>
  kind.value && way.value === "post" && categoryId.value ? kind.value : null,
);
const action = computed(() => {
  if (posting.value === "expense") return t("balance.record_expense");
  if (posting.value === "income") return t("balance.record_income");
  return t("balance.save_correction");
});

async function save() {
  if (!kind.value || wanted.value === null || saving.value) return;
  if (way.value === "post" && !categoryId.value) return;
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

// The caret in the amount, all of it selected: typing replaces it.
onMounted(() => {
  const field = body.value?.querySelector<HTMLInputElement>("input.amount");
  field?.focus();
  field?.select();
});
</script>

<template>
  <div ref="body">
    <UiForm @submit="save">
      <div class="balance-amount">
        <UiAmountField
          v-model="wanted"
          figure
          :exponent="exponent"
          :currency="account.currency"
          :aria-label="t('balance.new')"
        />
        <p v-if="kind" class="balance-was">
          {{ t("balance.was", { amount: exact(current) }) }} ·
          <span :class="kind === 'expense' ? 'down' : 'up'">{{ change }}</span>
        </p>
      </div>

      <div v-if="kind" class="balance-ways" role="radiogroup">
        <p class="balance-question">{{ t("balance.how") }}</p>
        <UiRadio v-model="way" value="adjust">
          <span class="balance-way">
            {{ t("balance.as_correction") }}
            <small>{{ t("balance.as_correction_hint") }}</small>
          </span>
        </UiRadio>
        <UiRadio v-model="way" value="post">
          <span class="balance-way">
            {{ t(kind === "expense" ? "balance.as_expense" : "balance.as_income") }}
            <small>{{ t("balance.as_post_hint") }}</small>
          </span>
          <UiCombobox
            v-if="way === 'post'"
            v-model="categoryId"
            class="balance-category"
            default-open
            :options="categoryOptions(kind)"
            :placeholder="t('balance.category')"
          />
        </UiRadio>
      </div>

      <UiTextField
        v-if="kind"
        v-model="description"
        maxlength="500"
        :placeholder="t('balance.description', { example: descriptionExample })"
      />

      <template #actions>
        <UiButton type="button" @click="emit('done')">{{ t("edit.cancel") }}</UiButton>
        <UiButton
          type="submit"
          variant="primary"
          :disabled="saving || !kind || (way === 'post' && !categoryId)"
        >
          {{ action }}
        </UiButton>
      </template>
    </UiForm>
  </div>
</template>

<style scoped>
.balance-amount {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
}
p {
  margin: 0;
}
.balance-was {
  color: var(--secondary);
}
.down {
  color: var(--danger);
}
.up {
  color: var(--income);
}
.balance-ways {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
}
.balance-question {
  font-weight: 500;
}
.balance-way {
  display: flex;
  flex-direction: column;
}
.balance-way small {
  color: var(--muted);
  font-size: var(--text-sm);
}
</style>
