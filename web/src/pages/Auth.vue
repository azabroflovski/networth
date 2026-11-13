<script setup lang="ts">
import { computed, ref } from "vue";
import { RouterLink, useRoute, useRouter } from "vue-router";
import { ApiError } from "@/api/client";
import { errorText, locale, t } from "@/i18n";
import { login, register } from "@/session";
import UiButton from "@/ui/UiButton.vue";
import UiTextField from "@/ui/UiTextField.vue";

const route = useRoute();
const router = useRouter();
const signup = computed(() => route.name === "register");

const name = ref("");
const email = ref("");
const password = ref("");
const error = ref<string | null>(null);
const fieldErrors = ref<Record<string, string>>({});
const busy = ref(false);

async function submit() {
  error.value = null;
  fieldErrors.value = {};
  busy.value = true;
  try {
    if (signup.value) await register(name.value.trim(), email.value.trim(), password.value);
    else await login(email.value.trim(), password.value);
    const next = typeof route.query.next === "string" ? route.query.next : "/";
    router.replace(next);
  } catch (e) {
    if (e instanceof ApiError && e.code === "invalid") {
      fieldErrors.value = Object.fromEntries(
        Object.entries(e.fields).map(([field, f]) => [field, errorText(f.code)]),
      );
    } else {
      error.value = e instanceof ApiError ? errorText(e.code) : t("auth.network");
    }
  } finally {
    busy.value = false;
  }
}
</script>

<template>
  <main class="auth">
    <h1>networth</h1>
    <form class="form" @submit.prevent="submit">
      <h2>{{ signup ? t("auth.register_title") : t("auth.login_title") }}</h2>
      <label v-if="signup">
        <span>{{ t("auth.name") }}</span>
        <UiTextField v-model="name" autocomplete="name" :invalid="!!fieldErrors.name" />
        <small v-if="fieldErrors.name">{{ fieldErrors.name }}</small>
      </label>
      <label>
        <span>{{ t("auth.email") }}</span>
        <UiTextField
          v-model="email"
          type="email"
          autocomplete="email"
          :invalid="!!fieldErrors.email"
        />
        <small v-if="fieldErrors.email">{{ fieldErrors.email }}</small>
      </label>
      <label>
        <span>{{ t("auth.password") }}</span>
        <UiTextField
          v-model="password"
          type="password"
          :autocomplete="signup ? 'new-password' : 'current-password'"
          :invalid="!!fieldErrors.password"
        />
        <small v-if="fieldErrors.password">{{ fieldErrors.password }}</small>
      </label>
      <p v-if="error" class="error">{{ error }}</p>
      <UiButton type="submit" variant="primary" :disabled="busy">
        {{ signup ? t("auth.register") : t("auth.login") }}
      </UiButton>
      <p class="switch">
        <RouterLink v-if="signup" :to="{ name: 'login' }">{{ t("auth.have_account") }}</RouterLink>
        <RouterLink v-else :to="{ name: 'register' }">{{ t("auth.no_account") }}</RouterLink>
        <button type="button" class="link" @click="locale = locale === 'ru' ? 'en' : 'ru'">
          {{ t("locale.switch") }}
        </button>
      </p>
    </form>
  </main>
</template>

<style scoped>
.auth {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--space-5);
  padding: 15vh var(--space-4) var(--space-6);
}
h1 {
  margin: 0;
  font-size: var(--text-lg);
  font-weight: 600;
}
.form {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
  width: min(340px, 100%);
}
h2 {
  margin: 0 0 var(--space-2);
  font-size: 22px;
  font-weight: 600;
}
label {
  display: grid;
  gap: var(--space-1);
}
label > span {
  color: var(--muted);
  font-size: var(--text-sm);
}
small,
.error {
  color: var(--danger);
  font-size: var(--text-sm);
}
.error {
  margin: 0;
}
.switch {
  display: flex;
  justify-content: space-between;
  margin: var(--space-2) 0 0;
  font-size: var(--text-sm);
}
.switch a {
  color: var(--accent);
  text-decoration: none;
}
.link {
  border: 0;
  background: none;
  color: var(--muted);
  cursor: pointer;
  font-size: var(--text-sm);
}
</style>
