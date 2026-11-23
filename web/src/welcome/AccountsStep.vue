<script setup lang="ts">
import { PhPlus } from "@phosphor-icons/vue";
import { ref } from "vue";
import AccountForm from "@/accounts/AccountForm.vue";
import type { AccountValues } from "@/accounts/kinds";
import { ApiError } from "@/lib/api/client";
import { t } from "@/lib/i18n";
import UiButton from "@/ui/UiButton.vue";
import { type AccountLine, type Draft, put, taken, valuesOf } from "./draft";
import DraftRow from "./DraftRow.vue";

// The accounts the workspace starts with, if any: added with the app's own
// form, listed, changed or removed from their ⋯.
const props = defineProps<{ draft: Draft }>();

// The account in the form: its key, "new", or none. An open form is asked
// about before the workspace is made without it.
const editing = ref<number | "new" | null>(null);
defineExpose({ formOpen: () => editing.value !== null });

async function save(values: AccountValues, key?: number) {
  if (taken(props.draft, values.name, key))
    throw new ApiError(422, "invalid", { name: { code: "duplicate", message: "" } });
  put(props.draft, values, key);
  editing.value = null;
}

const remove = (line: AccountLine) =>
  (props.draft.accounts = props.draft.accounts.filter((a) => a.key !== line.key));
</script>

<template>
  <section class="step">
    <h1>{{ t("welcome.accounts_title") }}</h1>
    <p class="text">{{ t("welcome.accounts_text") }}</p>

    <div v-if="draft.accounts.length" class="list">
      <template v-for="line in draft.accounts" :key="line.key">
        <div v-if="editing === line.key" class="panel">
          <AccountForm
            :initial="valuesOf(line)"
            :save="(v) => save(v, line.key)"
            :action="t('edit.save')"
            :cancel="t('edit.cancel')"
            embedded
            @cancel="editing = null"
          />
        </div>
        <DraftRow
          v-else
          :title="line.name"
          :detail="t(`account_type.${line.type}`)"
          :amount="line.opening_balance"
          :currency="line.currency"
          @edit="editing = line.key"
          @remove="remove(line)"
        />
      </template>
    </div>

    <div v-if="editing === 'new'" class="panel">
      <AccountForm
        :save="(v) => save(v)"
        :action="t('welcome.add')"
        :cancel="t('edit.cancel')"
        embedded
        @cancel="editing = null"
      />
    </div>
    <div v-else-if="editing === null">
      <UiButton @click="editing = 'new'">
        <PhPlus />
        {{ draft.accounts.length ? t("welcome.more_account") : t("welcome.add_account") }}
      </UiButton>
    </div>
  </section>
</template>

<style scoped>
@import "./step.css";
</style>
