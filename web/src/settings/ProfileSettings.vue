<script setup lang="ts">
import { computed, onMounted, ref } from "vue";
import { useRoute, useRouter } from "vue-router";
import { ApiError } from "@/api/client";
import type { Identity, Provider } from "@/api/types";
import { ask } from "@/confirm";
import { errorText, locale, t } from "@/i18n";
import { showError, showInfo } from "@/notice";
import { providerLook } from "@/providers";
import {
  identities,
  providerLinkUrl,
  providers,
  removePassword,
  session,
  setPassword,
  unlinkIdentity,
  updateProfile,
} from "@/session";
import UiButton from "@/ui/UiButton.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import UiTextField from "@/ui/UiTextField.vue";

// The person and their ways in: a code to the email always; a password if
// they set one; providers linked here (linking leaves for the provider and
// comes back to this section, with ?auth_error if it failed).
const route = useRoute();
const router = useRouter();
const fail = (e: unknown) => showError(e, (code) => t("error.save", { code }));

const saveName = (name: string) => updateProfile({ name }).catch(fail);

const created = computed(() =>
  session.user
    ? new Intl.DateTimeFormat(locale.value, { dateStyle: "long" }).format(
        new Date(session.user.inserted_at),
      )
    : "",
);

const ways = ref<Provider[]>([]);
const linked = ref<Identity[]>([]);
const load = async () => {
  [ways.value, linked.value] = await Promise.all([providers(), identities()]);
};
onMounted(async () => {
  const failed = route.query.auth_error;
  if (typeof failed === "string") {
    showInfo(t(`profile.link_error.${failed === "identity_taken" ? "taken" : "failed"}`));
    const { auth_error: _, ...query } = route.query;
    router.replace({ query });
  }
  await load().catch(fail);
});

// Providers that are on, each with its link if any.
const shown = computed(() =>
  ways.value.map((p) => ({ ...p, identity: linked.value.find((i) => i.provider === p.key) })),
);

const link = (key: string) => (window.location.href = providerLinkUrl(key, "/?settings=profile"));

async function unlink(identity: Identity) {
  const name = providerLook(identity.provider).name;
  const sure = await ask({
    title: t("profile.unlink_title", { provider: name }),
    text: t("profile.unlink_text", { provider: name }),
    confirm: t("profile.unlink"),
    danger: true,
  });
  if (!sure) return;
  await unlinkIdentity(identity.id).then(load).catch(fail);
}

// The password: a form opened to set or change it.
const editing = ref(false);
const current = ref("");
const password = ref("");
const repeat = ref("");
const errors = ref<Record<string, string>>({});

function openPassword() {
  current.value = password.value = repeat.value = "";
  errors.value = {};
  editing.value = true;
}

async function dropPassword() {
  const sure = await ask({
    title: t("profile.remove_title"),
    text: t("profile.remove_text"),
    confirm: t("profile.remove"),
    danger: true,
  });
  if (sure) await removePassword().catch(fail);
}

async function submit() {
  errors.value = {};
  if (password.value !== repeat.value) {
    errors.value = { repeat: t("profile.mismatch") };
    return;
  }
  try {
    const had = session.user?.has_password;
    await setPassword(password.value, had ? current.value : undefined);
    editing.value = false;
    showInfo(had ? t("profile.changed") : t("profile.set_done"));
  } catch (e) {
    if (e instanceof ApiError && e.code === "invalid") {
      errors.value = Object.fromEntries(
        Object.entries(e.fields).map(([field, f]) => [field, errorText(f.code)]),
      );
    } else {
      fail(e);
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
    <dt>{{ t("profile.created") }}</dt>
    <dd>{{ created }}</dd>
  </dl>

  <h2>{{ t("profile.ways") }}</h2>
  <ul class="ways">
    <li>
      <span class="what">
        {{ t("profile.way_code") }}
        <small>{{ t("profile.way_code_hint", { email: session.user?.email ?? "" }) }}</small>
      </span>
    </li>

    <li>
      <span class="what">
        {{ t("profile.password") }}
        <small>{{
          session.user?.has_password ? t("profile.password_set") : t("profile.none")
        }}</small>
      </span>
      <span v-if="!editing" class="actions">
        <UiButton v-if="session.user?.has_password" variant="quiet" @click="dropPassword">
          {{ t("profile.remove") }}
        </UiButton>
        <UiButton @click="openPassword">
          {{ session.user?.has_password ? t("profile.change") : t("profile.set") }}
        </UiButton>
      </span>
    </li>
    <li v-if="editing" class="panel">
      <form class="password" autocomplete="off" @submit.prevent="submit">
        <label v-if="session.user?.has_password">
          <span>{{ t("profile.current") }}</span>
          <UiTextField
            v-model="current"
            type="password"
            autocomplete="current-password"
            :invalid="!!errors.current_password"
          />
          <small v-if="errors.current_password" class="bad">{{ errors.current_password }}</small>
        </label>
        <label>
          <span>{{ t("profile.new") }}</span>
          <UiTextField
            v-model="password"
            type="password"
            autocomplete="new-password"
            :invalid="!!errors.password"
          />
          <small v-if="errors.password" class="bad">{{ errors.password }}</small>
        </label>
        <label>
          <span>{{ t("profile.repeat") }}</span>
          <UiTextField
            v-model="repeat"
            type="password"
            autocomplete="new-password"
            :invalid="!!errors.repeat"
          />
          <small v-if="errors.repeat" class="bad">{{ errors.repeat }}</small>
        </label>
        <p class="hint">{{ t("profile.hint") }}</p>
        <span class="form-actions">
          <UiButton @click="editing = false">{{ t("edit.cancel") }}</UiButton>
          <UiButton
            type="submit"
            variant="primary"
            :disabled="!password || (session.user?.has_password && !current)"
          >
            {{ session.user?.has_password ? t("profile.change") : t("profile.set") }}
          </UiButton>
        </span>
      </form>
    </li>

    <li v-for="p in shown" :key="p.key">
      <span class="what">
        <span class="provider">
          <component :is="providerLook(p.key).icon" :size="16" />
          {{ providerLook(p.key).name }}
        </span>
        <small>{{
          p.identity ? (p.identity.email ?? t("profile.linked")) : t("profile.not_linked")
        }}</small>
      </span>
      <span class="actions">
        <UiButton v-if="p.identity" variant="quiet" @click="unlink(p.identity)">
          {{ t("profile.unlink") }}
        </UiButton>
        <UiButton v-else @click="link(p.key)">{{ t("profile.link") }}</UiButton>
      </span>
    </li>
  </ul>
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
.hint,
.what small {
  color: var(--muted);
}
dd {
  margin: 0;
}
h2 {
  margin: var(--space-6) 0 var(--space-2);
  padding-top: var(--space-5);
  border-top: 1px solid var(--rule);
  font-size: var(--text-lg);
  font-weight: 600;
}
.ways {
  max-width: 640px;
  margin: 0;
  padding: 0;
  list-style: none;
}
.ways > li {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  min-height: 56px;
  padding: var(--space-2) 0;
  border-bottom: 1px solid var(--rule);
}
.ways > li:last-child {
  border-bottom: 0;
}
.what {
  display: flex;
  flex-direction: column;
  min-width: 0;
}
.what small {
  font-size: var(--text-sm);
}
.provider {
  display: inline-flex;
  align-items: center;
  gap: var(--space-2);
}
.actions,
.form-actions {
  display: flex;
  gap: var(--space-2);
}
.ways > li.panel {
  display: block;
  padding: var(--space-3) 0 var(--space-4);
}
.password {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
  max-width: 360px;
}
label {
  display: grid;
  gap: var(--space-1);
}
label > span {
  font-size: var(--text-sm);
}
.bad {
  color: var(--danger);
  font-size: var(--text-sm);
}
.hint {
  margin: 0;
  font-size: var(--text-sm);
}
</style>
