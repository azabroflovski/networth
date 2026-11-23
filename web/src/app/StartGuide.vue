<script setup lang="ts">
import { PhArrowRight, PhCheck, PhX } from "@phosphor-icons/vue";
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from "reka-ui";
import { computed, ref, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import { hasSpent } from "@/workspace/transactions";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import NewAccountDialog from "@/accounts/NewAccountDialog.vue";
import NewDebtDialog from "@/people/NewDebtDialog.vue";
import NewRecurringDialog from "@/recurring/NewRecurringDialog.vue";
import { session, workspace } from "./session";
import UiButton from "@/ui/UiButton.vue";
import { invitations, members } from "@/workspace/workspaces";
import { isOpenOwn } from "@/accounts/own";

// What a new workspace is set up with: a card at the foot of the sidebar
// naming the next step, all the steps in a panel by it. Each step opens the app's own dialog and makes
// the real thing (the first expense, the entry form on the operations page),
// and is ticked by what there is (an account, an expense, a payment, a debt,
// someone else in the workspace). Gone when all is done or closed; closing is
// the person's own, kept in the browser for this workspace.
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

const hasAccount = computed(() => store.accounts.some(isOpenOwn));

const open = ref(false);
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
  {
    key: "expense",
    done: spent.value,
    action: t("start.write"),
    run: () => {
      router.push({ name: "transactions", query: { entry: "new" } });
    },
  },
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
const next = computed(() => steps.value.find((s) => !s.done && !s.blocked));

function take(step: Step) {
  open.value = false;
  step.run();
}

function close() {
  open.value = false;
  closed.value = true;
  try {
    localStorage.setItem(closedKey(), "1");
  } catch {
    // Not kept: it comes back next time.
  }
}
</script>

<template>
  <PopoverRoot v-if="shown" v-model:open="open">
    <PopoverTrigger class="start-trigger">
      <span class="start-head">
        <span class="start-title">{{ t("start.title") }}</span>
        <span class="count">{{ t("start.count", { done, total: steps.length }) }}</span>
      </span>
      <span v-if="next" class="start-next">
        <span class="start-step">{{ t(`start.${next.key}`) }}</span>
        <PhArrowRight class="start-arrow" />
      </span>
    </PopoverTrigger>
    <PopoverPortal>
      <PopoverContent class="ui-start" side="right" align="end" :side-offset="8">
        <header class="ui-start-head">
          <span class="ui-start-title">{{ t("start.title") }}</span>
          <span class="ui-start-count">{{ t("start.count", { done, total: steps.length }) }}</span>
          <button type="button" class="ui-start-close" v-tip="t('start.close')" @click="close">
            <PhX />
          </button>
        </header>
        <div
          v-for="step in steps"
          :key="step.key"
          class="ui-start-step"
          :class="{ done: step.done }"
        >
          <span class="ui-start-mark"><PhCheck v-if="step.done" :size="12" weight="bold" /></span>
          <span class="ui-start-what">
            <span class="ui-start-name">{{ t(`start.${step.key}`) }}</span>
            <span v-if="!step.done" class="ui-start-hint">{{ t(`start.${step.key}_hint`) }}</span>
          </span>
          <template v-if="!step.done">
            <span v-if="step.blocked" class="ui-start-hint">{{ t("start.needs_account") }}</span>
            <UiButton v-else variant="link" @click="take(step)">{{ step.action }}</UiButton>
          </template>
        </div>
      </PopoverContent>
    </PopoverPortal>
  </PopoverRoot>

  <NewAccountDialog v-model:open="creatingAccount" />
  <NewRecurringDialog v-model:open="creatingRecurring" />
  <NewDebtDialog v-model:open="creatingDebt" />
</template>

<style scoped>
.start-trigger {
  display: flex;
  flex-direction: column;
  gap: 2px;
  width: 100%;
  margin-bottom: var(--space-2);
  padding: var(--space-2) var(--space-3);
  border: 0;
  border-radius: var(--radius-lg);
  background: var(--hover);
  color: var(--fg);
  font: inherit;
  text-align: left;
  cursor: pointer;
}
/* A soft ground, as the page's callouts, not a frame; a step darker when
   pointed at or open. */
.start-trigger:hover,
.start-trigger[data-state="open"] {
  background: var(--hover-strong);
}
.start-head,
.start-next {
  display: flex;
  align-items: center;
  gap: var(--space-2);
}
.start-title {
  flex: 1;
  font-size: var(--text-sm);
  color: var(--muted);
}
.count {
  color: var(--muted);
  font-size: var(--text-sm);
}
.start-step {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  color: var(--accent);
  font-weight: 500;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.start-arrow {
  flex: none;
  color: var(--accent);
}
</style>

<style>
/* Unscoped: the panel is portalled to body. */
.ui-start {
  z-index: 30;
  width: 420px;
  padding: var(--space-3) var(--space-4);
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  box-shadow: var(--surface-shadow);
}
.ui-start-head {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  margin-bottom: var(--space-2);
}
.ui-start-title {
  font-weight: 600;
}
.ui-start-count {
  flex: 1;
  color: var(--muted);
  font-size: var(--text-sm);
}
.ui-start-close {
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
.ui-start-close:hover {
  background: var(--hover);
  color: var(--fg);
}
.ui-start-step {
  display: grid;
  grid-template-columns: 18px minmax(0, 1fr) auto;
  gap: var(--space-3);
  align-items: center;
  min-height: 34px;
}
.ui-start-mark {
  display: inline-grid;
  place-items: center;
  width: 18px;
  height: 18px;
  border: 1px solid var(--rule-strong);
  border-radius: 50%;
}
.ui-start-step.done .ui-start-mark {
  border-color: var(--income);
  background: var(--income);
  color: var(--bg);
}
.ui-start-step.done .ui-start-name {
  color: var(--muted);
}
.ui-start-what {
  display: flex;
  flex-direction: column;
  min-width: 0;
}
.ui-start-hint {
  color: var(--muted);
  font-size: var(--text-sm);
}
</style>
