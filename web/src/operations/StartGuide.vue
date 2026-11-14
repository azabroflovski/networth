<script setup lang="ts">
import { PhCheck, PhX } from "@phosphor-icons/vue";
import { computed, ref, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import { hasSpent, store } from "@/data";
import { t } from "@/i18n";
import NewAccountDialog from "@/NewAccountDialog.vue";
import NewDebtDialog from "@/people/NewDebtDialog.vue";
import NewRecurringDialog from "@/recurring/NewRecurringDialog.vue";
import { session, workspace } from "@/session";
import UiButton from "@/ui/UiButton.vue";
import { invitations, members } from "@/workspaces";

// What a new workspace is set up with, done from where it lives: each step
// opens the app's own dialog and makes the real thing, and is ticked by
// what there is (an account, an expense, a payment, a debt, someone else in
// the workspace). Gone when all is done or closed; closing is the person's
// own, kept in the browser for this workspace.
const emit = defineEmits<{ entry: [] }>();
const route = useRoute();
const router = useRouter();

const closedKey = () => `start-closed:${session.workspaceId}`;
const closed = ref(false);
const spent = ref(true);
const shared = ref(true);
const owner = computed(() => workspace.value?.role === "owner");

// Others in the workspace, or asked to it; only its owner invites.
async function checkShared() {
  if (!owner.value) return;
  const [people, pending] = await Promise.all([members(), invitations()]);
  shared.value = people.length > 1 || pending.length > 0;
}

watch(
  () => session.workspaceId,
  async () => {
    try {
      closed.value = localStorage.getItem(closedKey()) === "1";
    } catch {
      closed.value = false;
    }
    if (closed.value) return;
    [spent.value] = await Promise.all([hasSpent(), checkShared()]).catch(() => [true]);
  },
  { immediate: true },
);

// An expense written on this page ticks its step at once.
watch(
  () => store.transactions,
  (list) => list.some((tx) => tx.type === "expense") && (spent.value = true),
);
// Back from settings (members): asked again.
watch(
  () => route.query.settings,
  (now, before) => before === "members" && !now && checkShared().catch(() => undefined),
);

const hasAccount = computed(() => store.accounts.some((a) => !a.person_id && !a.archived_at));

const creatingAccount = ref(false);
const creatingRecurring = ref(false);
const creatingDebt = ref(false);

type Step = {
  key: "account" | "expense" | "recurring" | "debts" | "share";
  done: boolean;
  action: string;
  run: () => void;
  blocked?: boolean;
};
const steps = computed<Step[]>(() => [
  {
    key: "account",
    done: hasAccount.value,
    action: t("start.add"),
    run: () => {
      creatingAccount.value = true;
    },
  },
  { key: "expense", done: spent.value, action: t("start.write"), run: () => emit("entry") },
  {
    key: "recurring",
    done: store.recurring.length > 0,
    action: t("start.add"),
    run: () => {
      creatingRecurring.value = true;
    },
    blocked: !hasAccount.value,
  },
  {
    key: "debts",
    done: store.accounts.some((a) => a.person_id),
    action: t("start.add"),
    run: () => {
      creatingDebt.value = true;
    },
  },
  ...(owner.value
    ? [
        {
          key: "share" as const,
          done: shared.value,
          action: t("start.invite"),
          run: () => {
            router.push({ query: { ...route.query, settings: "members" } });
          },
        },
      ]
    : []),
]);
const done = computed(() => steps.value.filter((s) => s.done).length);
const shown = computed(() => !closed.value && done.value < steps.value.length);

function close() {
  closed.value = true;
  try {
    localStorage.setItem(closedKey(), "1");
  } catch {
    // Not kept: it comes back next time.
  }
}
</script>

<template>
  <section v-if="shown" class="start">
    <header class="head">
      <span class="title">{{ t("start.title") }}</span>
      <span class="count">{{ t("start.count", { done, total: steps.length }) }}</span>
      <button type="button" class="close" v-tip="t('start.close')" @click="close">
        <PhX />
      </button>
    </header>
    <div v-for="step in steps" :key="step.key" class="step" :class="{ done: step.done }">
      <span class="mark"><PhCheck v-if="step.done" :size="12" weight="bold" /></span>
      <span class="what">
        <span class="name">{{ t(`start.${step.key}`) }}</span>
        <span v-if="!step.done" class="hint">{{ t(`start.${step.key}_hint`) }}</span>
      </span>
      <template v-if="!step.done">
        <span v-if="step.blocked" class="hint">{{ t("start.needs_account") }}</span>
        <UiButton v-else variant="link" @click="step.run()">{{ step.action }}</UiButton>
      </template>
    </div>
  </section>

  <NewAccountDialog v-model:open="creatingAccount" />
  <NewRecurringDialog v-model:open="creatingRecurring" />
  <NewDebtDialog v-model:open="creatingDebt" />
</template>

<style scoped>
.start {
  margin-bottom: var(--space-5);
  padding: var(--space-3) var(--space-4);
  border: 1px solid var(--rule-strong);
  border-radius: var(--radius);
}
.head {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  margin-bottom: var(--space-2);
}
.title {
  font-weight: 600;
}
.count {
  flex: 1;
  color: var(--muted);
  font-size: var(--text-sm);
}
.close {
  display: inline-grid;
  place-items: center;
  width: 26px;
  height: 26px;
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  cursor: pointer;
}
.close:hover {
  background: var(--hover);
  color: var(--fg);
}
.step {
  display: grid;
  grid-template-columns: 18px minmax(0, 1fr) auto;
  gap: var(--space-3);
  align-items: center;
  min-height: 34px;
}
.mark {
  display: inline-grid;
  place-items: center;
  width: 18px;
  height: 18px;
  border: 1px solid var(--rule-strong);
  border-radius: 50%;
}
.done .mark {
  border-color: var(--income);
  background: var(--income);
  color: var(--bg);
}
.done .name {
  color: var(--muted);
}
.what {
  display: flex;
  gap: var(--space-2);
  min-width: 0;
}
.hint {
  color: var(--muted);
  font-size: var(--text-sm);
}
.what .hint {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
</style>
