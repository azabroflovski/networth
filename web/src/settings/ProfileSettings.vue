<script setup lang="ts">
import { ref } from "vue";
import { ApiError } from "@/api/client";
import { errorText, t } from "@/i18n";
import { showError } from "@/notice";
import { changePassword, session, updateProfile } from "@/session";
import UiButton from "@/ui/UiButton.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import UiTextField from "@/ui/UiTextField.vue";

const saveName = (name: string) =>
  updateProfile(name).catch((e) => showError(e, (code) => t("error.save", { code })));

const current = ref("");
const password = ref("");
const repeat = ref("");
const errors = ref<Record<string, string>>({});
const done = ref(false);

async function submit() {
  errors.value = {};
  done.value = false;
  if (password.value !== repeat.value) {
    errors.value = { repeat: t("profile.mismatch") };
    return;
  }
  try {
    await changePassword(current.value, password.value);
    current.value = password.value = repeat.value = "";
    done.value = true;
  } catch (e) {
    if (e instanceof ApiError && e.code === "invalid") {
      errors.value = Object.fromEntries(
        Object.entries(e.fields).map(([field, f]) => [field, errorText(f.code)]),
      );
    } else {
      showError(e, (code) => t("error.save", { code }));
    }
  }
}
</script>

<template>
  <dl v-if="session.user" class="fields">
    <dt>{{ t("auth.name") }}</dt>
    <dd><UiInlineText :value="session.user.name" @save="saveName" /></dd>
    <dt>{{ t("auth.email") }}</dt>
    <dd>{{ session.user.email }}</dd>
  </dl>

  <h2>{{ t("profile.password") }}</h2>
  <form class="password" autocomplete="off" @submit.prevent="submit">
    <label>
      <span>{{ t("profile.current") }}</span>
      <UiTextField
        v-model="current"
        type="password"
        autocomplete="current-password"
        :invalid="!!errors.current_password"
      />
      <small v-if="errors.current_password">{{ errors.current_password }}</small>
    </label>
    <label>
      <span>{{ t("profile.new") }}</span>
      <UiTextField
        v-model="password"
        type="password"
        autocomplete="new-password"
        :invalid="!!errors.password"
      />
      <small v-if="errors.password">{{ errors.password }}</small>
    </label>
    <label>
      <span>{{ t("profile.repeat") }}</span>
      <UiTextField
        v-model="repeat"
        type="password"
        autocomplete="new-password"
        :invalid="!!errors.repeat"
      />
      <small v-if="errors.repeat">{{ errors.repeat }}</small>
    </label>
    <p class="hint">{{ done ? t("profile.changed") : t("profile.hint") }}</p>
    <UiButton type="submit" variant="primary" :disabled="!current || !password">
      {{ t("profile.change") }}
    </UiButton>
  </form>
</template>

<style scoped>
.fields {
  display: grid;
  grid-template-columns: 180px minmax(0, 360px);
  gap: var(--space-3) var(--space-4);
  align-items: center;
  margin: 0;
}
dt,
label > span,
.hint {
  color: var(--muted);
}
dd {
  margin: 0;
}
h2 {
  margin: var(--space-6) 0 var(--space-3);
  padding-top: var(--space-5);
  border-top: 1px solid var(--rule);
  font-size: var(--text-lg);
  font-weight: 600;
}
.password {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
  max-width: 360px;
}
.password :deep(.btn) {
  align-self: flex-start;
}
label {
  display: grid;
  gap: var(--space-1);
}
label > span {
  font-size: var(--text-sm);
}
small {
  color: var(--danger);
  font-size: var(--text-sm);
}
.hint {
  margin: 0;
  font-size: var(--text-sm);
}
</style>
