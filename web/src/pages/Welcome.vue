<script setup lang="ts">
import AppLogo from "@/app/AppLogo.vue";
import { PhArrowLeft, PhArrowRight } from "@phosphor-icons/vue";
import { computed, onMounted, reactive, ref, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import { ask } from "@/ui/confirm";
import { loadCurrencies, loadWorkspace } from "@/workspace/load";
import { timeZoneOptions } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { failedToSave } from "@/app/notice";
import { session } from "@/app/session";
import UiButton from "@/ui/UiButton.vue";
import AccountsStep from "@/welcome/AccountsStep.vue";
import { type Draft, newDraft, request } from "@/welcome/draft";
import PrepareStep from "@/welcome/PrepareStep.vue";
import { createWorkspace } from "@/workspace/workspaces";

// Making a workspace: what it is, then the accounts it starts with; it is
// created with them at once, and the rest (payments, debts) is done in the
// app. Nothing is made before, so going back changes anything and giving up
// leaves nothing behind. The draft is kept in the browser: a reload goes on.
const route = useRoute();
const router = useRouter();
// One more workspace (?new) can be given up; a first cannot.
const another = !!route.query.new;
const defaultName = () => t(another ? "welcome.another_name" : "welcome.default_name");

const zone = Intl.DateTimeFormat().resolvedOptions().timeZone;
const storageKey = `welcome:${session.user?.id}${another ? ":new" : ""}`;

function restore(): Draft {
  try {
    const saved = JSON.parse(localStorage.getItem(storageKey) ?? "null");
    if (saved?.version === 8) return saved;
  } catch {
    // A draft that does not read is started again.
  }
  return newDraft(timeZoneOptions().some((z) => z.value === zone) ? zone : "UTC");
}
const draft = reactive(restore());
watch(draft, (d) => localStorage.setItem(storageKey, JSON.stringify(d)), { deep: true });
const forget = () => localStorage.removeItem(storageKey);

// The account form picks among them.
onMounted(() => loadCurrencies().catch(() => undefined));

const steps = ["prepare", "accounts"] as const;
const index = computed(() => steps.indexOf(draft.step));

const accounts = ref<InstanceType<typeof AccountsStep>>();

const busy = ref(false);
async function create() {
  const unsaved =
    accounts.value?.formOpen() &&
    !(await ask({
      title: t("welcome.unsaved_title"),
      text: t("welcome.unsaved_text"),
      confirm: t("welcome.create_without"),
      cancel: t("welcome.back_to_form"),
    }));
  if (unsaved) return;
  busy.value = true;
  try {
    await createWorkspace(request(draft, locale.value, defaultName()));
    await loadWorkspace();
    forget();
    router.push({ name: "home" });
  } catch (e) {
    failedToSave(e);
  } finally {
    busy.value = false;
  }
}

function leave() {
  forget();
  router.push({ name: "home" });
}

function cancel() {
  forget();
  router.back();
}

const primary = () => (draft.step === "prepare" ? (draft.step = "accounts") : create());
</script>

<template>
  <div class="welcome">
    <AppLogo />
    <header class="head">
      <span>{{ t("welcome.step", { n: index + 1, total: steps.length }) }}</span>
      <button v-if="another" type="button" class="link" @click="cancel">
        {{ t("edit.cancel") }}
      </button>
    </header>

    <PrepareStep
      v-if="draft.step === 'prepare'"
      :draft="draft"
      :another="another"
      @next="primary"
      @joined="leave"
    />
    <AccountsStep v-else ref="accounts" :draft="draft" />

    <footer class="bar">
      <UiButton v-if="index > 0" :disabled="busy" @click="draft.step = 'prepare'">
        <PhArrowLeft />
        {{ t("welcome.back") }}
      </UiButton>
      <span class="gap" />
      <UiButton variant="primary" :disabled="busy" @click="primary">
        {{ draft.step === "prepare" ? t("welcome.continue") : t("welcome.create") }}
        <PhArrowRight v-if="draft.step === 'prepare'" />
      </UiButton>
    </footer>
  </div>
</template>

<style scoped>
.welcome {
  display: flex;
  flex-direction: column;
  gap: var(--space-5);
  max-width: 720px;
  margin: 0 auto;
  padding: var(--space-6) var(--space-4);
}
.head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  color: var(--muted);
  font-size: var(--text-sm);
}
.link {
  padding: 0;
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.link:hover {
  color: var(--fg);
  text-decoration: underline;
}
.bar {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  padding-top: var(--space-4);
  border-top: 1px solid var(--rule);
}
.gap {
  flex: 1;
}
</style>
