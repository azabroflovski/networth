<script setup lang="ts">
import { ref } from "vue";
import { ApiError } from "@/api/client";
import { errorText, t } from "@/i18n";
import { showError } from "@/notice";
import { session, setPassword, updateProfile } from "@/session";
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
    await setPassword(password.value, session.user?.has_password ? current.value : undefined);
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
    <dt>{{ t("profile.name") }}</dt>
    <dd><UiInlineText :value="session.user.name" @save="saveName" /></dd>
    <dt>{{ t("auth.email") }}</dt>
    <dd>{{ session.user.email }}</dd>
  </dl>

  <!-- One signs in by a code from the email; a password is the person's
       choice: set here, then changed with the current one. -->
  <h2>{{ t("profile.password") }}</h2>
  <p v-if="!session.user?.has_password" class="hint">{{ t("profile.none") }}</p>
  <form class="password" autocomplete="off" @submit.prevent="submit">
    <label v-if="session.user?.has_password">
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
    <p v-if="session.user?.has_password || done" class="hint">
      {{ done ? t("profile.changed") : t("profile.hint") }}
    </p>
    <UiButton
      type="submit"
      variant="primary"
      :disabled="!password || (session.user?.has_password && !current)"
    >
      {{ session.user?.has_password ? t("profile.change") : t("profile.set") }}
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
/* Said before the form: there is no password yet. */
h2 + .hint {
  max-width: 480px;
  margin-bottom: var(--space-4);
}
</style>
