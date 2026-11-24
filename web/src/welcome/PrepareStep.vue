<script setup lang="ts">
import { computed, onMounted, ref } from "vue";
import type { Invitation } from "@/lib/api/types";
import { timeZoneOptions } from "@/lib/dates";
import { LANGUAGES, type Locale, locale, t } from "@/lib/i18n";
import { failedToSave } from "@/app/notice";
import { session, setLanguage } from "@/app/session";
import UiButton from "@/ui/UiButton.vue";
import UiField from "@/ui/UiField.vue";
import UiFieldRow from "@/ui/UiFieldRow.vue";
import UiForm from "@/ui/UiForm.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiSelect from "@/ui/UiSelect.vue";
import UiTextField from "@/ui/UiTextField.vue";
import { acceptInvitation, myInvitations } from "@/workspace/workspaces";
import type { Draft } from "./draft";

// The workspace being made, said in the title and in a line of what it is.
// Joining one the person is invited to comes first, as the other way in
// (`joined`). Then its name, and what is guessed: the language of its
// categories, the time zone "today" follows. `another`: one more workspace.
const props = defineProps<{ draft: Draft; another?: boolean }>();
const emit = defineEmits<{ next: []; joined: [] }>();

// Until a name is typed it is the default one, in the language chosen.
const defaultName = () => t(props.another ? "welcome.another_name" : "welcome.default_name");
const name = computed({
  get: () => props.draft.name ?? defaultName(),
  set: (value: string) => (props.draft.name = value),
});

// A zone reads as its city and offset, and is found by them.
const zones = timeZoneOptions().map((z) => ({ value: z.value, label: z.chip }));
const languages = LANGUAGES.map((l) => ({ value: l.value, label: l.label }));

const invitations = ref<Invitation[]>([]);
onMounted(async () => {
  if (!props.another) invitations.value = await myInvitations().catch(() => []);
});

async function join(id: string) {
  try {
    await acceptInvitation(id);
    emit("joined");
  } catch (e) {
    failedToSave(e);
  }
}
</script>

<template>
  <section class="step">
    <div class="head">
      <span v-if="!another" class="greeting">
        {{ t("welcome.greeting", { name: session.user?.name ?? "" }) }}
      </span>
      <h1>{{ another ? t("welcome.another_title") : t("welcome.title") }}</h1>
      <p class="text">{{ t("welcome.what") }}</p>
    </div>

    <div v-for="inv in invitations" :key="inv.id" class="invited">
      <span>{{ t("workspace.invited", { name: inv.workspace_name ?? "" }) }}</span>
      <UiButton @click="join(inv.id)">{{ t("workspace.accept") }}</UiButton>
    </div>

    <UiForm class="fields" @submit="emit('next')">
      <UiField class="name" :label="t('welcome.name')">
        <UiTextField v-model="name" />
      </UiField>

      <UiFieldRow columns="160px 260px" :hint="t('welcome.guessed_hint')">
        <UiField as="div" :label="t('welcome.language')">
          <UiSelect
            :model-value="locale"
            :options="languages"
            @update:model-value="(l) => setLanguage(l as Locale)"
          />
        </UiField>
        <UiField as="div" :label="t('welcome.timezone')">
          <UiCombobox
            :model-value="draft.timezone"
            :options="zones"
            @update:model-value="(zone) => zone && (draft.timezone = zone)"
          />
        </UiField>
      </UiFieldRow>
      <button type="submit" hidden />
    </UiForm>
  </section>
</template>

<style scoped>
@import "./step.css";

.head {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}
.greeting {
  color: var(--muted);
}
.invited {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  padding: var(--space-3);
  border: 1px solid var(--accent);
  border-radius: var(--radius);
}
.fields {
  margin-top: var(--space-3);
}
.name {
  max-width: 360px;
}
</style>
