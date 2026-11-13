<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { createRecurring, exponentOf, store } from "@/data";
import { localDate } from "@/dates";
import { t } from "@/i18n";
import { showError } from "@/notice";
import { accountOptions } from "@/operations/options";
import { recentAccounts } from "@/recentAccounts";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiDatePicker from "@/ui/UiDatePicker.vue";
import UiDialog from "@/ui/UiDialog.vue";
import UiSelect from "@/ui/UiSelect.vue";
import UiTextField from "@/ui/UiTextField.vue";
import { parseSchedule } from "./schedule";
import { scheduleOptions, targetChanges, targetOptions } from "./targets";

// A recurring payment is set up once and then left alone, so its form takes
// the time to say what each field means; edits happen in the list.
const open = defineModel<boolean>("open", { default: false });

const firstAccount = () =>
  recentAccounts.value.find((id) => accountOptions.value.some((o) => o.value === id)) ??
  accountOptions.value[0]?.value ??
  null;

const blank = () => ({
  description: "",
  amount: null as string | null,
  varies: false,
  accountId: firstAccount(),
  target: null as string | null,
  schedule: "month:1",
  anchorOn: localDate(),
  auto: false,
});
const form = ref(blank());
const tried = ref(false);
const saving = ref(false);

watch(open, (value) => {
  if (value) {
    form.value = blank();
    tried.value = false;
  }
});

const currency = computed(
  () => store.accounts.find((a) => a.id === form.value.accountId)?.currency,
);
const transfer = computed(() => form.value.target?.startsWith("acc:") ?? false);
const missingAmount = computed(() => !form.value.varies && !form.value.amount);

// An automatic payment needs a known amount: nothing can ask for it then.
watch(
  () => form.value.varies,
  (varies) => {
    if (varies) form.value.auto = false;
  },
);

async function submit() {
  tried.value = true;
  const f = form.value;
  if (!f.accountId || missingAmount.value || saving.value) return;
  saving.value = true;
  try {
    await createRecurring({
      ...targetChanges(f.target),
      account_id: f.accountId,
      amount: f.varies ? null : f.amount,
      description: f.description.trim() || null,
      ...parseSchedule(f.schedule),
      anchor_on: f.anchorOn,
      auto: f.auto,
    });
    open.value = false;
  } catch (e) {
    showError(e, (code) => t("error.save", { code }));
  } finally {
    saving.value = false;
  }
}
</script>

<template>
  <UiDialog v-model:open="open" :title="t('recurring.new_title')">
    <form class="form" @submit.prevent="submit">
      <label class="label" for="recurring-name">{{ t("recurring.field.name") }}</label>
      <UiTextField
        id="recurring-name"
        v-model="form.description"
        :placeholder="t('recurring.name_placeholder')"
      />

      <span class="label">{{ t("recurring.field.amount") }}</span>
      <div class="stack">
        <UiAmountField
          v-if="!form.varies"
          v-model="form.amount"
          :exponent="exponentOf(currency ?? '')"
          :currency="currency"
          placeholder="0"
          :invalid="tried && missingAmount"
        />
        <label class="check">
          <input v-model="form.varies" type="checkbox" />
          {{ t("recurring.field.varies") }}
        </label>
      </div>

      <span class="label">{{ t("recurring.field.account") }}</span>
      <UiCombobox
        v-model="form.accountId"
        :options="accountOptions"
        :placeholder="accountOptions.length ? t('entry.account') : t('recurring.field.no_accounts')"
        :invalid="tried && !form.accountId"
      />

      <span class="label">
        {{ transfer ? t("recurring.field.to") : t("recurring.field.category") }}
      </span>
      <UiCombobox
        v-model="form.target"
        :options="targetOptions(form.accountId)"
        :placeholder="t('operation.no_category')"
      />

      <span class="label">{{ t("recurring.field.schedule") }}</span>
      <UiSelect v-model="form.schedule" :options="scheduleOptions()" />

      <span class="label">{{ t("recurring.field.first") }}</span>
      <div class="inline"><UiDatePicker v-model="form.anchorOn" with-icon /></div>

      <label v-if="!form.varies" class="check wide">
        <input v-model="form.auto" type="checkbox" />
        <span>
          {{ t("recurring.field.auto") }}
          <small>{{ t("recurring.field.auto_hint") }}</small>
        </span>
      </label>

      <div class="actions">
        <UiButton @click="open = false">{{ t("edit.cancel") }}</UiButton>
        <UiButton type="submit" variant="primary" :disabled="saving">
          {{ t("recurring.save") }}
        </UiButton>
      </div>
    </form>
  </UiDialog>
</template>

<style scoped>
.form {
  display: grid;
  grid-template-columns: 120px minmax(0, 1fr);
  gap: var(--space-3) var(--space-3);
  align-items: start;
}
.label {
  display: flex;
  align-items: center;
  min-height: 32px;
  color: var(--muted);
}
.inline {
  display: flex;
  align-items: center;
  min-height: 32px;
}
.stack {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}
.check {
  display: flex;
  align-items: flex-start;
  gap: var(--space-2);
  cursor: pointer;
}
.check input {
  margin: 3px 0 0;
  accent-color: var(--accent);
}
.check small {
  display: block;
  color: var(--muted);
  font-size: var(--text-sm);
}
.check.wide {
  grid-column: 1 / -1;
}
/* In a form the date lines up with the text inside the fields, not past them. */
.inline :deep(.date-trigger) {
  margin-left: 0;
}
.actions {
  display: flex;
  grid-column: 1 / -1;
  justify-content: flex-end;
  gap: var(--space-2);
  margin-top: var(--space-2);
}
</style>
