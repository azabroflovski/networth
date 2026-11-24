<script setup lang="ts">
import { computed } from "vue";
import { currencyOptions } from "@/rates/choice";
import { refresh } from "@/workspace/load";
import { timeZoneOptions } from "@/lib/dates";
import { t } from "@/lib/i18n";
import { failedToSave } from "@/app/notice";
import { workspace } from "@/app/session";
import DangerZone from "@/settings/DangerZone.vue";
import UiInlineCombobox from "@/ui/UiInlineCombobox.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import { updateWorkspace } from "@/workspace/workspaces";

const owner = computed(() => workspace.value?.role === "owner");
const zones = timeZoneOptions();

const currencies = computed(() => currencyOptions([workspace.value?.base_currency ?? ""]));

const save = (changes: { name?: string; timezone?: string }) =>
  updateWorkspace(changes).catch(failedToSave);

// The totals are counted in it: shown again once it changes.
async function saveBase(base_currency: string) {
  try {
    await updateWorkspace({ base_currency });
    await refresh();
  } catch (e) {
    failedToSave(e);
  }
}
</script>

<template>
  <dl v-if="workspace" class="fields">
    <dt>{{ t("settings.workspace_name") }}</dt>
    <dd>
      <UiInlineText :value="workspace.name" :disabled="!owner" @save="(name) => save({ name })" />
    </dd>
    <dt>{{ t("settings.timezone") }}</dt>
    <dd>
      <UiInlineCombobox
        :value="workspace.timezone"
        :options="zones"
        :disabled="!owner"
        @save="(timezone) => save({ timezone })"
      />
    </dd>
    <dt>{{ t("settings.base_currency") }}</dt>
    <dd class="with-hint">
      <UiInlineCombobox
        :value="workspace.base_currency"
        :options="currencies"
        :disabled="!owner"
        @save="saveBase"
      />
      <small>{{ t("settings.base_currency_hint") }}</small>
    </dd>
    <dt>{{ t("settings.role") }}</dt>
    <dd>{{ t(`role.${workspace.role}`) }}</dd>
  </dl>
  <section v-if="owner" class="danger">
    <h3>{{ t("settings.delete_workspace") }}</h3>
    <DangerZone />
  </section>
</template>

<style scoped>
.fields {
  display: grid;
  grid-template-columns: 180px minmax(0, 360px);
  gap: var(--space-3) var(--space-4);
  align-items: baseline;
  margin: 0;
}
dt {
  color: var(--muted);
}
dd {
  margin: 0;
}
.with-hint {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 2px;
}
.with-hint small {
  color: var(--muted);
  font-size: var(--text-sm);
}
.danger {
  margin-top: var(--space-6);
  padding-top: var(--space-5);
  border-top: 1px solid var(--rule);
}
h3 {
  margin: 0 0 var(--space-2);
  color: var(--danger);
  font-size: var(--text);
  font-weight: 600;
}
</style>
