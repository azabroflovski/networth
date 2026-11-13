<script setup lang="ts">
import { computed } from "vue";
import { t } from "@/i18n";
import { showError } from "@/notice";
import { workspace } from "@/session";
import DangerZone from "@/settings/DangerZone.vue";
import UiInlineCombobox from "@/ui/UiInlineCombobox.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import { updateWorkspace } from "@/workspaces";

const owner = computed(() => workspace.value?.role === "owner");
const zones = Intl.supportedValuesOf("timeZone").map((z) => ({ value: z, label: z }));

const save = (changes: { name?: string; timezone?: string }) =>
  updateWorkspace(changes).catch((e) => showError(e, (code) => t("error.save", { code })));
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
  align-items: center;
  margin: 0;
}
dt {
  color: var(--muted);
}
dd {
  margin: 0;
}
.danger {
  margin-top: var(--space-6);
  padding-top: var(--space-5);
  border-top: 1px solid var(--rule);
}
h3 {
  margin: 0 0 var(--space-2);
  color: var(--danger);
  font-size: var(--text-base);
  font-weight: 600;
}
</style>
