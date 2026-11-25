<script setup lang="ts">
import SettingsIntro from "./SettingsIntro.vue";
import { PhPlus } from "@phosphor-icons/vue";
import { computed, nextTick, ref, watch } from "vue";
import { useRouter } from "vue-router";
import type { Invitation, Member } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import { failedToLoad, failedToSave } from "@/app/notice";
import { session, workspace } from "@/app/session";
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
} from "@/workspace/workspaces";
import UiLineList from "@/ui/UiLineList.vue";
import UiLineItem from "@/ui/UiLineItem.vue";

const router = useRouter();
const list = ref<Member[]>([]);
const pending = ref<Invitation[]>([]);
const email = ref("");
const inviting = ref(false);
const emailField = ref<InstanceType<typeof UiTextField>>();

async function startInvite() {
  inviting.value = true;
  await nextTick();
  emailField.value?.focus();
}
const owner = computed(() => workspace.value?.role === "owner");
const roles = computed(() => [
  { value: "owner" as const, label: t("role.owner") },
  { value: "member" as const, label: t("role.member") },
]);

async function load() {
  try {
    list.value = await members();
    pending.value = owner.value ? await invitations() : [];
  } catch (e) {
    failedToLoad(e);
  }
}
watch(() => session.workspaceId, load, { immediate: true });

async function changeRole(member: Member, role: Member["role"] | undefined) {
  if (!role || role === member.role) return;
  try {
    await setRole(member.user_id, role);
    await load();
  } catch (e) {
    failedToSave(e);
    await load();
  }
}

async function remove(member: Member) {
  try {
    const self = member.user_id === session.user?.id;
    await removeMember(member.user_id);
    if (self) router.push({ name: "home" });
    else await load();
  } catch (e) {
    failedToSave(e);
  }
}

async function sendInvite() {
  const value = email.value.trim();
  if (!value) return;
  try {
    await invite(value);
    email.value = "";
    inviting.value = false;
    await load();
  } catch (e) {
    failedToSave(e);
  }
}

async function revoke(id: string) {
  try {
    await revokeInvitation(id);
    await load();
  } catch (e) {
    failedToSave(e);
  }
}
</script>

<template>
  <SettingsIntro>{{ t("settings.members_intro") }}</SettingsIntro>

  <!-- One list of the workspace's people: who is in, then who is asked in. -->
  <UiLineList class="list">
    <UiLineItem v-for="m in list" :key="m.user_id">
      <span class="who">
        {{ m.name }}
        <small>{{ m.email }}</small>
      </span>
      <UiInlineCombobox
        v-if="owner"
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
        <UiButton variant="quiet" size="sm" class="remove" v-bind="bind">
          {{
            armed
              ? t("settings.confirm")
              : m.user_id === session.user?.id
                ? t("settings.leave")
                : t("settings.remove_member")
          }}
        </UiButton>
      </UiConfirm>
    </UiLineItem>
    <template v-if="owner">
      <UiLineItem v-for="inv in pending" :key="inv.id">
        <span class="who">{{ inv.email }}</span>
        <span class="muted">{{ t("settings.waiting") }}</span>
        <UiConfirm v-slot="{ armed, bind }" @confirm="revoke(inv.id)">
          <UiButton variant="quiet" size="sm" class="remove" v-bind="bind">
            {{ armed ? t("settings.revoke_confirm") : t("settings.revoke") }}
          </UiButton>
        </UiConfirm>
      </UiLineItem>
    </template>
  </UiLineList>

  <!-- The owner asks someone in: the field only once asked for. -->
  <template v-if="owner">
    <form v-if="inviting" class="invite" @submit.prevent="sendInvite">
      <div class="invite-row">
        <UiTextField
          ref="emailField"
          v-model="email"
          type="email"
          :placeholder="t('settings.invite_email')"
          @keydown.esc="inviting = false"
        />
        <UiButton type="submit" variant="primary">{{ t("settings.invite") }}</UiButton>
        <UiButton @click="inviting = false">{{ t("edit.cancel") }}</UiButton>
      </div>
      <p class="hint">{{ t("settings.invite_hint") }}</p>
    </form>
    <UiButton v-else class="invite-open" @click="startInvite">
      <PhPlus /> {{ t("settings.invite") }}
    </UiButton>
  </template>
</template>

<style scoped>
.list {
  max-width: 640px;
}
/* Who, the role, the way out: in columns. */
.list > li {
  display: grid;
  grid-template-columns: minmax(0, 1fr) 140px 110px;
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
.remove {
  justify-self: end;
}
.invite,
.invite-open {
  margin-top: var(--space-4);
}
.invite-row {
  display: flex;
  gap: var(--space-2);
  max-width: 560px;
}
.hint {
  margin: var(--space-2) 0 0;
  color: var(--muted);
  font-size: var(--text-sm);
}
</style>
