<script setup lang="ts">
import { computed, onMounted, ref, watch } from "vue";
import { exponentOf } from "@/lib/money";
import type { NewRecurring } from "@/workspace/recurring";
import { store } from "@/workspace/store";
import { localDate } from "@/lib/dates";
import { example, t } from "@/lib/i18n";
import { failedToSave } from "@/app/notice";
import { accountOptions } from "@/transactions/options";
import { recentAccounts } from "@/accounts/recent";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiButton from "@/ui/UiButton.vue";
import UiCheckbox from "@/ui/UiCheckbox.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiField from "@/ui/UiField.vue";
import UiFieldGroup from "@/ui/UiFieldGroup.vue";
import UiFieldRow from "@/ui/UiFieldRow.vue";
import UiForm from "@/ui/UiForm.vue";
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
  <UiForm @submit="submit">
    <UiField :label="t('recurring.field.name')">
      <UiTextField
        ref="nameField"
        v-model="form.description"
        :placeholder="t('recurring.name_placeholder', { example: nameExample })"
      />
    </UiField>

    <UiFieldGroup>
      <UiFieldRow>
        <UiField v-if="!form.varies" :label="t('recurring.field.amount')">
          <UiAmountField
            v-model="form.amount"
            :exponent="exponentOf(currency ?? '')"
            :currency="currency"
            placeholder="0"
            :invalid="tried && missingAmount"
          />
        </UiField>
        <UiField as="div" :label="t('recurring.field.account')">
          <UiCombobox
            v-model="form.accountId"
            :options="accountOptions"
            :placeholder="
              accountOptions.length ? t('entry.account') : t('recurring.field.no_accounts')
            "
            :invalid="tried && !form.accountId"
          />
        </UiField>
      </UiFieldRow>
      <UiCheckbox v-model="form.varies">{{ t("recurring.field.varies") }}</UiCheckbox>
      <UiField as="div" :label="transfer ? t('recurring.field.to') : t('recurring.field.category')">
        <UiCombobox
          v-model="form.target"
          :options="targetOptions(form.accountId)"
          :placeholder="t('transaction.no_category')"
        />
      </UiField>
    </UiFieldGroup>

    <UiFieldGroup>
      <UiFieldRow>
        <UiField as="div" :label="t('recurring.field.schedule')">
          <UiSelect v-model="form.schedule" :options="scheduleOptions()" />
        </UiField>
        <UiField as="div" :label="t('recurring.field.first')">
          <div class="inline"><UiDatePicker v-model="form.anchorOn" with-icon /></div>
        </UiField>
      </UiFieldRow>
      <UiCheckbox v-if="!form.varies" v-model="form.auto" :hint="t('recurring.field.auto_hint')">
        {{ t("recurring.field.auto") }}
      </UiCheckbox>
    </UiFieldGroup>

    <template #actions>
      <UiButton v-if="cancel" @click="emit('cancel')">{{ cancel }}</UiButton>
      <UiButton type="submit" variant="primary" :disabled="saving">
        {{ t("recurring.save") }}
      </UiButton>
    </template>
  </UiForm>
</template>

<style scoped>
/* The date sits in line with the text inside the fields: the picker hangs
   left of its box by its own padding, so the box makes room for it. */
.inline {
  display: flex;
  align-items: center;
  min-height: var(--control-h);
  padding-left: var(--space-2);
}
</style>
