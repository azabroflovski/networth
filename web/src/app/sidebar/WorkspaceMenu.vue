<script setup lang="ts">
import { PhGear, PhPlus } from "@phosphor-icons/vue";
import { computed } from "vue";
import { useRoute, useRouter } from "vue-router";
import { t } from "@/lib/i18n";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import { selectWorkspace, session, workspace } from "../session";
import SidebarSwitcher from "./SidebarSwitcher.vue";

// The workspace, a quiet word above its name saying what it is; its menu
// switches to another, makes a new one, opens its settings (the activity
// log among them).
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
</style>
