<script setup lang="ts">
import { computed, onMounted, ref, watch } from "vue";
import { exponentOf } from "@/lib/money";
import type { NewRecurring } from "@/workspace/recurring";
import { store } from "@/workspace/store";
import { localDate } from "@/lib/dates";
import { example, t } from "@/lib/i18n";
import { failedToSave } from "@/ui/notice";
import { accountOptions } from "@/transactions/options";
import { recentAccounts } from "@/accounts/recent";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiDatePicker from "@/ui/UiDatePicker.vue";
import UiSelect from "@/ui/UiSelect.vue";
import UiTextField from "@/ui/UiTextField.vue";
import { parseSchedule } from "./schedule";
import { scheduleOptions, targetChanges, targetOptions } from "./targets";

// A recurring payment is set up once and then left alone, so its form takes
// the time to say what each field means; edits happen in the list. What is
// done with it is `save`'s; `cancel` names the way out.
const props = defineProps<{
  save: (values: NewRecurring) => Promise<unknown>;
  cancel?: string;
}>();
const nameExample = example("recurring");
const emit = defineEmits<{ cancel: [] }>();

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
    await props.save({
      ...targetChanges(f.target),
      account_id: f.accountId,
      amount: f.varies ? null : f.amount,
      description: f.description.trim() || null,
      ...parseSchedule(f.schedule),
      anchor_on: f.anchorOn,
      auto: f.auto,
    });
  } catch (e) {
    failedToSave(e);
  } finally {
    saving.value = false;
  }
}

// The caret starts in the name, as in the new account form.
const nameField = ref<InstanceType<typeof UiTextField>>();
onMounted(() => (nameField.value?.$el as HTMLInputElement | undefined)?.focus());
</script>

<template>
  <!-- Three groups, told apart by air rather than headings: what it is,
       how much and from where, when. -->
  <form class="form" @submit.prevent="submit">
    <div class="group">
      <label class="field">
        <span class="label">{{ t("recurring.field.name") }}</span>
        <UiTextField
          id="recurring-name"
          ref="nameField"
          v-model="form.description"
          :placeholder="t('recurring.name_placeholder', { example: nameExample })"
        />
      </label>
    </div>

    <div class="group">
      <div class="pair" :class="{ single: form.varies }">
        <div v-if="!form.varies" class="field">
          <span class="label">{{ t("recurring.field.amount") }}</span>
          <UiAmountField
            v-model="form.amount"
            :exponent="exponentOf(currency ?? '')"
            :currency="currency"
            placeholder="0"
            :invalid="tried && missingAmount"
          />
        </div>
        <div class="field">
          <span class="label">{{ t("recurring.field.account") }}</span>
          <UiCombobox
            v-model="form.accountId"
            :options="accountOptions"
            :placeholder="
              accountOptions.length ? t('entry.account') : t('recurring.field.no_accounts')
            "
            :invalid="tried && !form.accountId"
          />
        </div>
      </div>
      <label class="check">
        <input v-model="form.varies" type="checkbox" />
        {{ t("recurring.field.varies") }}
      </label>
      <div class="field">
        <span class="label">
          {{ transfer ? t("recurring.field.to") : t("recurring.field.category") }}
        </span>
        <UiCombobox
          v-model="form.target"
          :options="targetOptions(form.accountId)"
          :placeholder="t('transaction.no_category')"
        />
      </div>
    </div>

    <div class="group">
      <div class="pair">
        <div class="field">
          <span class="label">{{ t("recurring.field.schedule") }}</span>
          <UiSelect v-model="form.schedule" :options="scheduleOptions()" />
        </div>
        <div class="field">
          <span class="label">{{ t("recurring.field.first") }}</span>
          <div class="inline"><UiDatePicker v-model="form.anchorOn" with-icon /></div>
        </div>
      </div>
      <label v-if="!form.varies" class="check">
        <input v-model="form.auto" type="checkbox" />
        <span>
          {{ t("recurring.field.auto") }}
          <small>{{ t("recurring.field.auto_hint") }}</small>
        </span>
      </label>
    </div>

    <div class="actions">
      <UiButton v-if="cancel" @click="emit('cancel')">{{ cancel }}</UiButton>
      <UiButton type="submit" variant="primary" :disabled="saving">
        {{ t("recurring.save") }}
      </UiButton>
    </div>
  </form>
</template>

<style scoped>
/* Entering something new: captions over fields, related fields side by
   side, more air between the groups than within them. */
.form {
  display: grid;
  gap: var(--space-5);
}
.group {
  display: grid;
  gap: var(--space-3);
}
.pair {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(0, 1fr);
  gap: var(--space-3);
}
.pair.single {
  grid-template-columns: minmax(0, 1fr);
}
.field {
  display: grid;
  gap: var(--space-1);
  min-width: 0;
}
.label {
  color: var(--muted);
  font-size: var(--text-sm);
}
.inline {
  display: flex;
  align-items: center;
  min-height: var(--control-h);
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
/* In a form the date lines up with the text inside the fields, not past them. */
.inline :deep(.date-trigger) {
  margin-left: 0;
}
.actions {
  display: flex;
  justify-content: flex-end;
  gap: var(--space-2);
}
</style>
