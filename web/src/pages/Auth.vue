<script setup lang="ts">
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from "vue";
import { RouterLink, useRoute, useRouter } from "vue-router";
import { ApiError } from "@/lib/api/client";
import { errorText, LANGUAGES, locale, t } from "@/lib/i18n";
import type { Provider } from "@/lib/api/types";
import { providerLook } from "@/app/providers";
import { login, providerSignInUrl, providers, sendCode, signInWithCode } from "@/app/session";
import UiButton from "@/ui/UiButton.vue";
import UiLink from "@/ui/UiLink.vue";
import UiSelect from "@/ui/UiSelect.vue";
import CodeStep from "@/auth/CodeStep.vue";
import EmailStep from "@/auth/EmailStep.vue";
import NameStep from "@/auth/NameStep.vue";

// Signing in, and up, on one page: the email, then the code sent to it; a
// new email gives its name and becomes an account. A password, if one was
// set in the app, signs in instead of the code. The providers that are on
// (Google, …) sit below and leave for the provider; the language is chosen
// at the foot. What went wrong is said by its field, or once above the button
// (a provider's failure comes back as ?auth_error). The steps' fields are
// their own components; what is sent and what comes back is here.
const route = useRoute();
const router = useRouter();

type Step = "email" | "code" | "name";
const step = ref<Step>("email");
const withPassword = ref(false);

const email = ref("");
const code = ref("");
const name = ref("");
const password = ref("");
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
  codeState.value = null;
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
  if (e.code === "mail_failed") return t("auth.mail_failed");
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
    await sendCode(email.value.trim(), locale.value);
    code.value = "";
    step.value = "code";
    startWait();
  });

// A new email is asked for its name; the code stays good meanwhile.
// The code's own state: checked, then right for a moment, so the app does
// not open out of nowhere; wrong, the cells are cleared for another try.
const codeState = ref<"checking" | "right" | null>(null);
const RIGHT_FOR = 600;
const checkCode = async () => {
  await attempt(
    async () => {
      codeState.value = "checking";
      try {
        await signInWithCode(email.value.trim(), code.value.trim());
      } finally {
        codeState.value = null;
      }
      codeState.value = "right";
      await new Promise((resolve) => setTimeout(resolve, RIGHT_FOR));
      await done();
    },
    (fields) => {
      if (fields.length !== 1 || fields[0] !== "name") return false;
      step.value = "name";
      return true;
    },
  );
  if (fieldErrors.value.code) {
    code.value = "";
    focusFirst();
  }
};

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

const year = new Date().getFullYear();

const heading = computed(() =>
  step.value === "code"
    ? t("auth.code_title")
    : step.value === "name"
      ? t("auth.name_title")
      : t("auth.login_title"),
);

// Leaves the app for the provider; it comes back signed in.
function signInWith(provider: Provider) {
  const next = typeof route.query.next === "string" ? route.query.next : undefined;
  window.location.href = providerSignInUrl(provider.key, next);
}
</script>

<template>
  <!-- One column: the whole logo large, the way in under it, the language
       and terms at the foot of the screen. -->
  <main class="auth">
    <span class="wordmark" role="img" aria-label="networth" />

    <div class="side">
      <div class="column">
        <form ref="form" class="form" novalidate @submit.prevent="submit">
          <h1>{{ heading }}</h1>

          <EmailStep
            v-if="step === 'email'"
            v-model:email="email"
            v-model:password="password"
            v-model:with-password="withPassword"
            :error="fieldErrors.email"
          />
          <CodeStep
            v-else-if="step === 'code'"
            v-model="code"
            :email="email.trim()"
            :error="fieldErrors.code"
            :state="codeState"
          />
          <NameStep v-else v-model="name" :email="email.trim()" :error="fieldErrors.name" />

          <p v-if="error" class="bad" role="alert">{{ error }}</p>

          <UiButton type="submit" variant="primary" class="submit" :disabled="busy">
            <template v-if="step === 'email' && !withPassword">{{ t("auth.get_code") }}</template>
            <template v-else-if="step === 'name'">{{ t("auth.register") }}</template>
            <template v-else>{{ t("auth.login") }}</template>
          </UiButton>

          <!-- The other way in, quiet under the button: the code is the usual one. -->
          <p v-if="step === 'email'" class="other-way">
            <UiLink @click="withPassword = !withPassword">
              {{ withPassword ? t("auth.with_code") : t("auth.with_password") }}
            </UiLink>
          </p>
          <p v-if="step === 'code'" class="links">
            <UiLink :disabled="wait > 0 || busy" @click="askCode">
              {{ wait > 0 ? t("auth.resend_in", { seconds: wait }) : t("auth.resend") }}
            </UiLink>
            <UiLink @click="step = 'email'">{{ t("auth.other_email") }}</UiLink>
          </p>
        </form>

        <template v-if="step === 'email' && ways.length">
          <div class="or">
            <span>{{ t("auth.or") }}</span>
          </div>
          <div class="providers">
            <UiButton
              v-for="p in ways"
              :key="p.key"
              variant="outline"
              class="provider"
              @click="signInWith(p)"
            >
              <component :is="providerLook(p.key).icon" :size="18" />
              {{ t("auth.continue_with", { provider: providerLook(p.key).name }) }}
            </UiButton>
          </div>
        </template>
      </div>

      <footer class="foot">
        <UiSelect
          v-model="locale"
          inline
          :options="LANGUAGES"
          :aria-label="t('profile.language')"
        />
        <RouterLink :to="{ name: 'terms' }" class="ui-quiet-line">{{ t("auth.terms") }}</RouterLink>
        <RouterLink :to="{ name: 'privacy' }" class="ui-quiet-line">{{
          t("auth.privacy")
        }}</RouterLink>
        <span>© {{ year }} {{ t("app.name") }}</span>
      </footer>
    </div>
  </main>
</template>

<style scoped>
.auth {
  display: flex;
  flex-direction: column;
  align-items: center;
  min-height: 100vh;
  padding: var(--space-6) var(--space-4) var(--space-5);
}
/* The logo in the theme's colours (--logo), over the form, not a banner. */
.wordmark {
  width: min(300px, 80%);
  aspect-ratio: 2538 / 846;
  margin-top: 8vh;
  background: var(--logo) center / contain no-repeat;
}
.side {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  width: 100%;
}
.column {
  margin-top: var(--space-6);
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
  text-align: center;
  font-size: var(--text-lg);
  font-weight: 600;
}
.bad {
  margin: 0;
  color: var(--danger);
  font-size: var(--text-sm);
}
.submit,
.provider {
  justify-content: center;
}
.links {
  display: flex;
  justify-content: space-between;
  margin: 0;
  font-size: var(--text-sm);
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
.foot {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  align-items: center;
  gap: var(--space-1) var(--space-4);
  margin-top: auto;
  padding-top: var(--space-6);
  color: var(--muted);
  font-size: var(--text-sm);
}
.other-way {
  margin: 0;
  font-size: var(--text-sm);
  text-align: center;
}
/* On a phone the logo smaller and higher, so the keyboard does not cover
   the field. */
@media (max-width: 599px) {
  .wordmark {
    width: min(220px, 70%);
    margin-top: 2vh;
  }
  .column {
    margin-top: var(--space-5);
  }
}
</style>
