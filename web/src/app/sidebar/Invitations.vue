<script setup lang="ts">
import { PhCaretRight, PhEnvelopeSimple } from "@phosphor-icons/vue";
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from "reka-ui";
import { ref, watch } from "vue";
import { useRouter } from "vue-router";
import type { Invitation } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import UiBadge from "@/ui/UiBadge.vue";
import UiButton from "@/ui/UiButton.vue";
import { failedToSave } from "@/app/notice";
import { acceptInvitation, declineInvitation, myInvitations } from "@/workspace/workspaces";
import { session } from "../session";

// Invitations to others' workspaces: a short line under the workspace's own,
// as the first steps are at the foot; by it, a card for each saying who
// invites, where, and what joining means, to accept or decline.
const router = useRouter();

const invitations = ref<Invitation[]>([]);
const open = ref(false);
watch(
  () => session.user?.id,
  async () => {
    invitations.value = await myInvitations().catch(() => []);
  },
  { immediate: true },
);

const drop = (id: string) => {
  invitations.value = invitations.value.filter((i) => i.id !== id);
  if (!invitations.value.length) open.value = false;
};

async function accept(id: string) {
  try {
    await acceptInvitation(id);
    drop(id);
    open.value = false;
    router.push({ name: "home" });
  } catch (e) {
    failedToSave(e);
  }
}

async function decline(id: string) {
  try {
    await declineInvitation(id);
    drop(id);
  } catch (e) {
    failedToSave(e);
  }
}
</script>

<template>
  <PopoverRoot v-if="invitations.length" v-model:open="open">
    <PopoverTrigger class="invited">
      <PhEnvelopeSimple :size="16" />
      <span class="invited-text">{{ t("invitation.title") }}</span>
      <UiBadge v-if="invitations.length > 1">{{ invitations.length }}</UiBadge>
      <PhCaretRight :size="12" class="invited-caret" />
    </PopoverTrigger>
    <PopoverPortal>
      <PopoverContent class="ui-invitations" side="right" align="start" :side-offset="8">
        <section v-for="inv in invitations" :key="inv.id" class="ui-invitation">
          <span class="ui-invitation-by">
            {{
              inv.invited_by_name
                ? t("invitation.by", { name: inv.invited_by_name })
                : t("invitation.label")
            }}
          </span>
          <span class="ui-invitation-name">{{ inv.workspace_name }}</span>
          <p class="ui-invitation-text">{{ t("invitation.what") }}</p>
          <span class="ui-invitation-actions">
            <UiButton variant="primary" @click="accept(inv.id)">{{
              t("workspace.accept")
            }}</UiButton>
            <UiButton variant="quiet" @click="decline(inv.id)">{{
              t("invitation.decline")
            }}</UiButton>
          </span>
        </section>
      </PopoverContent>
    </PopoverPortal>
  </PopoverRoot>
</template>

<style scoped>
/* A soft ground, as the first steps at the foot, not a frame; a step darker
   when pointed at or open. */
.invited {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  width: 100%;
  padding: var(--space-2) var(--space-3);
  border: 0;
  border-radius: var(--radius-lg);
  background: var(--hover);
  color: var(--fg);
  font: inherit;
  text-align: left;
  cursor: pointer;
}
.invited:hover,
.invited[data-state="open"] {
  background: var(--hover-strong);
}
.invited-text {
  flex: 1;
  min-width: 0;
}
.invited-caret {
  color: var(--muted);
}
</style>

<style>
/* Unscoped: the panel is portalled to body. */
.ui-invitations {
  z-index: 30;
  display: flex;
  flex-direction: column;
  gap: var(--space-5);
  width: 340px;
  padding: var(--space-4);
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  box-shadow: var(--surface-shadow);
}
.ui-invitation {
  display: flex;
  flex-direction: column;
}
.ui-invitation-by {
  color: var(--muted);
  font-size: var(--text-sm);
}
.ui-invitation-name {
  font-size: var(--text-lg);
  font-weight: 600;
  overflow-wrap: anywhere;
}
.ui-invitation-text {
  margin: var(--space-2) 0 var(--space-3);
  color: var(--secondary);
  font-size: var(--text-sm);
}
.ui-invitation-actions {
  display: flex;
  gap: var(--space-2);
}
</style>
