<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { useRouter } from "vue-router";
import type { Invitation, Member } from "@/api/types";
import { t } from "@/i18n";
import { showError } from "@/notice";
import { session, workspace } from "@/session";
import UiButton from "@/ui/UiButton.vue";
import UiConfirm from "@/ui/UiConfirm.vue";
import UiInlineCombobox from "@/ui/UiInlineCombobox.vue";
import UiTextField from "@/ui/UiTextField.vue";
import {
  invitations,
  invite,
  members,
  removeMember,
  revokeInvitation,
  setRole,
} from "@/workspaces";

const router = useRouter();
const list = ref<Member[]>([]);
const pending = ref<Invitation[]>([]);
const email = ref("");
const owner = computed(() => workspace.value?.role === "owner");
const roles = computed(() => [
  { value: "owner" as const, label: t("role.owner") },
  { value: "member" as const, label: t("role.member") },
]);
const fail = (e: unknown) => showError(e, (code) => t("error.save", { code }));

async function load() {
  try {
    list.value = await members();
    pending.value = owner.value ? await invitations() : [];
  } catch (e) {
    showError(e, (code) => t("error.load", { code }));
  }
}
watch(() => session.workspaceId, load, { immediate: true });

async function changeRole(member: Member, role: Member["role"] | undefined) {
  if (!role || role === member.role) return;
  try {
    await setRole(member.user_id, role);
    await load();
  } catch (e) {
    fail(e);
    await load();
  }
}

async function remove(member: Member) {
  try {
    const self = member.user_id === session.user?.id;
    await removeMember(member.user_id);
    if (self) router.push({ name: "operations" });
    else await load();
  } catch (e) {
    fail(e);
  }
}

async function sendInvite() {
  const value = email.value.trim();
  if (!value) return;
  try {
    await invite(value);
    email.value = "";
    await load();
  } catch (e) {
    fail(e);
  }
}

async function revoke(id: string) {
  try {
    await revokeInvitation(id);
    await load();
  } catch (e) {
    fail(e);
  }
}
</script>

<template>
  <ul class="list">
    <li v-for="m in list" :key="m.user_id">
      <span class="who">
        {{ m.name }}
        <small>{{ m.email }}</small>
      </span>
      <UiInlineCombobox
        v-if="owner"
        class="role"
        :value="m.role"
        :options="roles"
        @save="(r) => changeRole(m, r as Member['role'])"
      />
      <span v-else class="muted">{{ t(`role.${m.role}`) }}</span>
      <UiConfirm
        v-if="owner || m.user_id === session.user?.id"
        v-slot="{ armed, bind }"
        @confirm="remove(m)"
      >
        <button type="button" class="remove" v-bind="bind">
          {{
            armed
              ? t("settings.confirm")
              : m.user_id === session.user?.id
                ? t("settings.leave")
                : t("settings.remove_member")
          }}
        </button>
      </UiConfirm>
    </li>
  </ul>

  <template v-if="owner">
    <h3>{{ t("settings.invitations") }}</h3>
    <ul v-if="pending.length" class="list">
      <li v-for="inv in pending" :key="inv.id">
        <span class="who">{{ inv.email }}</span>
        <span class="muted">{{ t("settings.waiting") }}</span>
        <UiConfirm v-slot="{ armed, bind }" @confirm="revoke(inv.id)">
          <button type="button" class="remove" v-bind="bind">
            {{ armed ? t("settings.revoke_confirm") : t("settings.revoke") }}
          </button>
        </UiConfirm>
      </li>
    </ul>
    <form class="invite" @submit.prevent="sendInvite">
      <UiTextField v-model="email" type="email" :placeholder="t('settings.invite_email')" />
      <UiButton type="submit">{{ t("settings.invite") }}</UiButton>
    </form>
    <p class="hint">{{ t("settings.invite_hint") }}</p>
  </template>
</template>

<style scoped>
.list {
  max-width: 640px;
  margin: 0;
  padding: 0;
  list-style: none;
}
.list li {
  display: grid;
  grid-template-columns: minmax(0, 1fr) 140px 110px;
  align-items: center;
  gap: var(--space-3);
  min-height: 44px;
  border-bottom: 1px solid var(--rule);
}
.who {
  display: flex;
  flex-direction: column;
  min-width: 0;
}
.who small,
.muted {
  color: var(--muted);
}
.who small {
  font-size: var(--text-sm);
}
.role {
  justify-self: start;
}
.remove {
  justify-self: end;
  padding: 2px var(--space-2);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  font-size: var(--text-sm);
  cursor: pointer;
}
.remove:hover,
.remove.armed {
  color: var(--danger);
  background: var(--hover);
}
h3 {
  margin: var(--space-5) 0 var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
  font-weight: 500;
}
.invite {
  display: flex;
  gap: var(--space-2);
  max-width: 480px;
  margin-top: var(--space-3);
}
.hint {
  margin: var(--space-2) 0 0;
  color: var(--muted);
  font-size: var(--text-sm);
}
</style>
