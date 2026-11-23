<script setup lang="ts">
import type { Person } from "@/lib/api/types";
import { createAccount } from "@/workspace/accounts";
import { createPerson } from "@/workspace/people";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import DebtForm from "@/people/DebtForm.vue";
import { type DebtValues, newPersonName, signedDebt } from "@/people/debt";
import UiDialog from "@/ui/UiDialog.vue";

const open = defineModel<boolean>("open", { default: false });
const emit = defineEmits<{ created: [person: Person] }>();

async function save(debt: DebtValues) {
  const name = newPersonName(debt.person);
  const person: Person = name
    ? await createPerson(name)
    : store.people.find((p) => p.id === debt.person)!;
  await createAccount({
    type: "person",
    person_id: person.id,
    currency: debt.currency,
    opening_balance: signedDebt(debt),
  });
  open.value = false;
  emit("created", person);
}
</script>

<template>
  <UiDialog v-model:open="open" :title="t('debt.new_title')">
    <DebtForm :save="save" :cancel="t('edit.cancel')" @cancel="open = false" />
  </UiDialog>
</template>
