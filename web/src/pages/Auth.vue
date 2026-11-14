<script setup lang="ts">
import { PhEye, PhEyeSlash } from "@phosphor-icons/vue";
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import { ApiError } from "@/api/client";
import { errorText, locale, t } from "@/i18n";
import { showInfo } from "@/notice";
import type { Provider } from "@/api/types";
import { providerLook } from "@/providers";
import { login, providerSignInUrl, providers, sendCode, signInWithCode } from "@/session";
import UiButton from "@/ui/UiButton.vue";
import UiTextField from "@/ui/UiTextField.vue";

// Signing in, and up, on one page: the email, then the code sent to it; a
// new email gives its name and becomes an account. A password, if one was
// set in the app, signs in instead of the code. Providers (Google, …) sit
// below: one that is on leaves for it, one not yet set up says so. What
// went wrong is said by its field, or once above the button (a provider's
// failure comes back as ?auth_error).
const route = useRoute();
const router = useRouter();

type Step = "email" | "code" | "name";
const step = ref<Step>("email");
const withPassword = ref(false);

const email = ref("");
const code = ref("");
const name = ref("");
const password = ref("");
const visible = ref(false);
const error = ref<string | null>(null);
const fieldErrors = ref<Record<string, string>>({});
const busy = ref(false);
const form = ref<HTMLFormElement>();

const focusFirst = () => nextTick(() => form.value?.querySelector("input")?.focus());
const ways = ref<Provider[]>([]);
onMounted(async () => {
  focusFirst();
  const failed = route.query.auth_error;
  if (typeof failed === "string") error.value = providerError(failed);
  ways.value = await providers().catch(() => []);
});

const providerError = (reason: string) =>
  ["cancelled", "email_unconfirmed", "invalid_state"].includes(reason)
    ? t(`auth.provider_error.${reason}` as never)
    : t("auth.provider_error.failed");
watch([step, withPassword], () => {
  error.value = null;
  fieldErrors.value = {};
  focusFirst();
});

// "Send again" waits a minute after a code went out.
const wait = ref(0);
let ticker: ReturnType<typeof setInterval> | undefined;
function startWait() {
  wait.value = 60;
  clearInterval(ticker);
  ticker = setInterval(() => (wait.value = Math.max(0, wait.value - 1)), 1000);
}
onUnmounted(() => clearInterval(ticker));

function fieldText(field: string, reason: string) {
  if (field === "code" && reason === "wrong") return t("auth.code_wrong");
  if (field === "code" && reason === "expired") return t("auth.code_expired");
  return errorText(reason);
}

function attemptText(e: unknown) {
  if (!(e instanceof ApiError)) return t("auth.network");
  if (e.code === "invalid_credentials") return t("auth.wrong");
  if (e.code === "rate_limited") return t("auth.too_many");
  return errorText(e.code);
}

// Runs one attempt; field errors go by their fields, the rest above the button.
async function attempt(run: () => Promise<void>, onFields?: (fields: string[]) => boolean) {
  if (busy.value) return;
  error.value = null;
  fieldErrors.value = {};
  busy.value = true;
  try {
    await run();
  } catch (e) {
    if (e instanceof ApiError && e.code === "invalid") {
      if (onFields?.(Object.keys(e.fields))) return;
      fieldErrors.value = Object.fromEntries(
        Object.entries(e.fields).map(([field, f]) => [field, fieldText(field, f.code)]),
      );
    } else {
      error.value = attemptText(e);
    }
  } finally {
    busy.value = false;
  }
}

const done = () => router.replace(typeof route.query.next === "string" ? route.query.next : "/");

const askCode = () =>
  attempt(async () => {
    await sendCode(email.value.trim());
    code.value = "";
    step.value = "code";
    startWait();
  });

// A new email is asked for its name; the code stays good meanwhile.
const checkCode = () =>
  attempt(
    async () => {
      await signInWithCode(email.value.trim(), code.value.trim());
      await done();
    },
    (fields) => {
      if (fields.length !== 1 || fields[0] !== "name") return false;
      step.value = "name";
      return true;
    },
  );

const createAccount = () =>
  attempt(async () => {
    await signInWithCode(email.value.trim(), code.value.trim(), name.value.trim());
    await done();
  });

const passwordLogin = () =>
  attempt(async () => {
    await login(email.value.trim(), password.value);
    await done();
  });

// Six digits sign in at once, without a press.
watch(code, (value) => {
  if (step.value === "code" && /^\d{6}$/.test(value.trim())) checkCode();
});

function submit() {
  if (step.value === "email") return withPassword.value ? passwordLogin() : askCode();
  if (step.value === "code") return checkCode();
  return createAccount();
}

const heading = computed(() =>
  step.value === "code"
    ? t("auth.code_title")
    : step.value === "name"
      ? t("auth.name_title")
      : t("auth.login_title"),
);

// Leaves the app for the provider; it comes back signed in.
function signInWith(provider: Provider) {
  if (!provider.enabled) {
    showInfo(t("auth.soon", { provider: providerLook(provider.key).name }));
    return;
  }
  const next = typeof route.query.next === "string" ? route.query.next : undefined;
  window.location.href = providerSignInUrl(provider.key, next);
}
</script>

<template>
  <main class="auth">
    <button type="button" class="language" @click="locale = locale === 'ru' ? 'en' : 'ru'">
      {{ t("locale.switch") }}
    </button>

    <div class="column">
      <form ref="form" class="form" novalidate @submit.prevent="submit">
        <h1>{{ heading }}</h1>

        <template v-if="step === 'email'">
          <label class="field">
            <span class="caption">{{ t("auth.email") }}</span>
            <UiTextField
              v-model="email"
              type="email"
              autocomplete="email"
              :invalid="!!fieldErrors.email"
            />
            <small v-if="fieldErrors.email" class="bad">{{ fieldErrors.email }}</small>
            <small v-else-if="!withPassword" class="hint">{{ t("auth.invited_hint") }}</small>
          </label>

          <label v-if="withPassword" class="field">
            <span class="caption">{{ t("auth.password") }}</span>
            <span class="secret">
              <UiTextField
                v-model="password"
                :type="visible ? 'text' : 'password'"
                autocomplete="current-password"
              />
              <button
                type="button"
                class="eye"
                :aria-label="visible ? t('auth.hide_password') : t('auth.show_password')"
                v-tip="visible ? t('auth.hide_password') : t('auth.show_password')"
                @click="visible = !visible"
              >
                <PhEyeSlash v-if="visible" />
                <PhEye v-else />
              </button>
            </span>
          </label>
        </template>

        <template v-else-if="step === 'code'">
          <p class="text">{{ t("auth.code_sent", { email: email.trim() }) }}</p>
          <label class="field">
            <span class="caption">{{ t("auth.code") }}</span>
            <UiTextField
              v-model="code"
              class="code"
              inputmode="numeric"
              autocomplete="one-time-code"
              maxlength="6"
              :invalid="!!fieldErrors.code"
            />
            <small v-if="fieldErrors.code" class="bad">{{ fieldErrors.code }}</small>
            <small v-else class="hint">{{ t("auth.code_hint") }}</small>
          </label>
        </template>

        <template v-else>
          <p class="text">{{ t("auth.name_text", { email: email.trim() }) }}</p>
          <label class="field">
            <span class="caption">{{ t("auth.name") }}</span>
            <UiTextField v-model="name" autocomplete="name" :invalid="!!fieldErrors.name" />
            <small v-if="fieldErrors.name" class="bad">{{ fieldErrors.name }}</small>
          </label>
        </template>

        <p v-if="error" class="bad attempt" role="alert">{{ error }}</p>

        <UiButton type="submit" variant="primary" class="submit" :disabled="busy">
          <template v-if="step === 'email' && !withPassword">{{ t("auth.get_code") }}</template>
          <template v-else-if="step === 'name'">{{ t("auth.register") }}</template>
          <template v-else>{{ t("auth.login") }}</template>
        </UiButton>

        <p class="links">
          <template v-if="step === 'email'">
            <button type="button" class="link" @click="withPassword = !withPassword">
              {{ withPassword ? t("auth.with_code") : t("auth.with_password") }}
            </button>
          </template>
          <template v-else-if="step === 'code'">
            <button type="button" class="link" :disabled="wait > 0 || busy" @click="askCode">
              {{ wait > 0 ? t("auth.resend_in", { seconds: wait }) : t("auth.resend") }}
            </button>
            <button type="button" class="link" @click="step = 'email'">
              {{ t("auth.other_email") }}
            </button>
          </template>
        </p>
      </form>

      <template v-if="step === 'email' && ways.length">
        <div class="or">
          <span>{{ t("auth.or") }}</span>
        </div>
        <div class="providers">
          <UiButton v-for="p in ways" :key="p.key" class="provider" @click="signInWith(p)">
            <component :is="providerLook(p.key).icon" :size="18" />
            {{ t("auth.continue_with", { provider: providerLook(p.key).name }) }}
          </UiButton>
        </div>
      </template>
    </div>
  </main>
</template>

<style scoped>
.auth {
  position: relative;
  display: flex;
  justify-content: center;
  min-height: 100vh;
  padding: 14vh var(--space-4) var(--space-6);
}
.language {
  position: absolute;
  top: var(--space-4);
  right: var(--space-5);
  padding: 0;
  border: 0;
  background: none;
  color: var(--muted);
  font: inherit;
  font-size: var(--text-sm);
  cursor: pointer;
}
.language:hover {
  color: var(--fg);
}
.column {
  display: flex;
  flex-direction: column;
  gap: var(--space-5);
  width: min(360px, 100%);
}
.form {
  display: flex;
  flex-direction: column;
  gap: var(--space-4);
}
h1 {
  margin: 0;
  font-size: 22px;
  font-weight: 600;
}
.text {
  margin: calc(-1 * var(--space-2)) 0 0;
  color: var(--muted);
}
.field {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
}
.caption,
.hint {
  color: var(--muted);
  font-size: var(--text-sm);
}
.bad {
  color: var(--danger);
  font-size: var(--text-sm);
}
.attempt {
  margin: 0;
}
.code :deep(input),
.code {
  letter-spacing: 0.3em;
  font-variant-numeric: tabular-nums;
}
.secret {
  position: relative;
  display: block;
}
.secret :deep(input) {
  padding-right: 36px;
}
.eye {
  position: absolute;
  top: 50%;
  right: 4px;
  display: inline-grid;
  place-items: center;
  width: 28px;
  height: 28px;
  translate: 0 -50%;
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  cursor: pointer;
}
.eye:hover {
  background: var(--hover);
  color: var(--fg);
}
.submit,
.provider {
  justify-content: center;
}
.submit {
  margin-top: var(--space-1);
}
.links {
  display: flex;
  justify-content: space-between;
  margin: 0;
}
.link {
  padding: 0;
  border: 0;
  background: none;
  color: var(--accent);
  font: inherit;
  font-size: var(--text-sm);
  cursor: pointer;
}
.link:disabled {
  color: var(--muted);
  cursor: default;
}
.link:not(:disabled):hover {
  text-decoration: underline;
}
.or {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  color: var(--muted);
  font-size: var(--text-sm);
}
.or::before,
.or::after {
  content: "";
  flex: 1;
  border-top: 1px solid var(--rule);
}
.providers {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}
.provider {
  border: 1px solid var(--rule-strong);
}
</style>
