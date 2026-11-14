<script setup lang="ts">
import { computed, onMounted, ref } from "vue";
import type { Invitation } from "@/api/types";
import { timeZoneOptions } from "@/dates";
import { LANGUAGES, type Locale, locale, t } from "@/i18n";
import { showError } from "@/notice";
import { session, setLanguage } from "@/session";
import UiButton from "@/ui/UiButton.vue";
import UiCombobox from "@/ui/UiCombobox.vue";
import UiSelect from "@/ui/UiSelect.vue";
import UiTextField from "@/ui/UiTextField.vue";
import { acceptInvitation, myInvitations } from "@/workspaces";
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
    showError(e, (code) => t("error.save", { code }));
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

    <form class="fields" @submit.prevent="emit('next')">
      <label class="field name">
        <span class="caption">{{ t("welcome.name") }}</span>
        <UiTextField v-model="name" />
      </label>

      <div class="row">
        <label class="field">
          <span class="caption">{{ t("welcome.language") }}</span>
          <UiSelect
            :model-value="locale"
            :options="languages"
            @update:model-value="(l) => setLanguage(l as Locale)"
          />
        </label>
        <div class="field">
          <span class="caption">{{ t("welcome.timezone") }}</span>
          <UiCombobox
            :model-value="draft.timezone"
            :options="zones"
            @update:model-value="(zone) => zone && (draft.timezone = zone)"
          />
        </div>
      </div>
      <p class="hint">{{ t("welcome.guessed_hint") }}</p>
      <button type="submit" hidden />
    </form>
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
  display: flex;
  flex-direction: column;
  gap: var(--space-4);
  margin-top: var(--space-3);
}
.field {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
  min-width: 0;
}
.name {
  max-width: 360px;
}
.row {
  display: grid;
  grid-template-columns: 160px 260px;
  gap: var(--space-3);
}
.caption,
.hint {
  color: var(--muted);
  font-size: var(--text-sm);
}
.hint {
  margin: 0;
}
.row + .hint {
  margin-top: calc(-1 * var(--space-2));
}
@media (max-width: 560px) {
  .row {
    grid-template-columns: minmax(0, 1fr);
  }
}
</style>
