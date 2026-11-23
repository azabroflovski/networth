<script setup lang="ts">
import { PhGear, PhPlus } from "@phosphor-icons/vue";
import { computed, ref, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import type { Invitation } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import UiButton from "@/ui/UiButton.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import { failedToSave } from "@/ui/notice";
import { acceptInvitation, myInvitations } from "@/workspace/workspaces";
import { selectWorkspace, session, workspace } from "../session";
import SidebarSwitcher from "./SidebarSwitcher.vue";

// The workspace, a quiet word above its name saying what it is; its menu
// switches to another, makes a new one, opens its settings (the activity
// log among them). Under it, invitations to join others.
const route = useRoute();
const router = useRouter();

const menu = computed<MenuItem[]>(() => [
  ...session.workspaces.map((w) => ({
    label: w.name,
    checked: w.id === session.workspaceId,
    select: () => {
      if (w.id === session.workspaceId) return;
      selectWorkspace(w.id);
      router.push({ name: "home" });
    },
  })),
  {
    label: t("workspace.new"),
    icon: PhPlus,
    select: () => router.push({ name: "welcome", query: { new: "1" } }),
  },
  "separator",
  {
    label: t("nav.settings"),
    icon: PhGear,
    select: () => router.push({ query: { ...route.query, settings: "workspace" } }),
  },
]);

const invitations = ref<Invitation[]>([]);
watch(
  () => session.user?.id,
  async () => {
    invitations.value = await myInvitations().catch(() => []);
  },
  { immediate: true },
);

async function accept(id: string) {
  try {
    await acceptInvitation(id);
    invitations.value = invitations.value.filter((i) => i.id !== id);
    router.push({ name: "home" });
  } catch (e) {
    failedToSave(e);
  }
}
</script>

<template>
  <UiMenu :items="menu">
    <template #trigger>
      <SidebarSwitcher>
        <span class="what">
          <span class="label">{{ t("workspace.label") }}</span>
          <span class="name">{{ workspace?.name }}</span>
        </span>
      </SidebarSwitcher>
    </template>
  </UiMenu>

  <div v-for="inv in invitations" :key="inv.id" class="invitation">
    <span>{{ t("workspace.invited", { name: inv.workspace_name ?? "" }) }}</span>
    <UiButton class="accept" @click="accept(inv.id)">{{ t("workspace.accept") }}</UiButton>
  </div>
</template>

<style scoped>
.what {
  display: flex;
  flex: 1;
  flex-direction: column;
  min-width: 0;
}
.label {
  color: var(--muted);
  font-size: var(--text-xs);
  line-height: 1.3;
}
.name {
  overflow: hidden;
  font-size: var(--text);
  font-weight: 600;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.invitation {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
  padding: var(--space-2);
  border: 1px solid var(--rule);
  border-radius: var(--radius);
  font-size: var(--text-sm);
}
.accept {
  align-self: flex-start;
}
</style>
