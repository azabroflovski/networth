<script setup lang="ts">
import { onMounted, ref } from "vue";
import type { Session } from "@/lib/api/types";
import { ask } from "@/ui/confirm";
import { locale, t } from "@/lib/i18n";
import { failedToSave } from "@/app/notice";
import { endOtherSessions, endSession, listSessions } from "@/app/session";
import UiButton from "@/ui/UiButton.vue";
import { describeDevice } from "./device";
import UiBadge from "@/ui/UiBadge.vue";
import UiConfirm from "@/ui/UiConfirm.vue";

// Signed-in devices: this one first, the others can be signed out.
const sessions = ref<Session[]>([]);
const load = async () => {
  sessions.value = await listSessions().catch(() => []);
};
onMounted(load);

const seen = (at: string) =>
  new Intl.DateTimeFormat(locale.value, {
    day: "numeric",
    month: "long",
    hour: "2-digit",
    minute: "2-digit",
  }).format(new Date(at));

async function end(id: string) {
  await endSession(id).catch(failedToSave);
  await load();
}

async function endOthers() {
  const sure = await ask({
    title: t("sessions.sign_out_others_title"),
    text: t("sessions.sign_out_others_text"),
    confirm: t("sessions.sign_out_others"),
  });
  if (!sure) return;
  await endOtherSessions().catch(failedToSave);
  await load();
}
</script>

<template>
  <p class="hint">{{ t("sessions.hint") }}</p>
  <ul class="list">
    <li v-for="s in sessions" :key="s.id">
      <span class="device">
        <span class="name">
          {{ describeDevice(s.user_agent) ?? t("sessions.unknown_device") }}
          <UiBadge v-if="s.current" variant="strong">{{ t("sessions.this_device") }}</UiBadge>
        </span>
        <small>
          {{ s.current ? t("sessions.now") : t("sessions.seen", { when: seen(s.last_seen_at) }) }}
          · {{ t(`sessions.method.${s.method}` as never) }}
          <template v-if="s.ip"> · {{ s.ip }}</template>
        </small>
      </span>
      <UiConfirm v-if="!s.current" v-slot="{ armed, bind }" @confirm="end(s.id)">
        <button type="button" class="end" v-bind="bind">
          {{ armed ? t("sessions.sign_out_confirm") : t("sessions.sign_out") }}
        </button>
      </UiConfirm>
    </li>
  </ul>
  <UiButton v-if="sessions.length > 1" class="others" @click="endOthers">
    {{ t("sessions.sign_out_others") }}
  </UiButton>
</template>

<style scoped>
.hint {
  margin: 0 0 var(--space-3);
  color: var(--muted);
}
.list {
  margin: 0 0 var(--space-3);
  padding: 0;
  list-style: none;
}
.list li {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: var(--space-3);
  padding: var(--space-2) 0;
  border-bottom: 1px solid var(--rule);
}
.list li:last-child {
  border-bottom: 0;
}
.device {
  display: flex;
  flex-direction: column;
}
.name {
  display: flex;
  align-items: center;
  gap: var(--space-2);
}
.device small {
  color: var(--muted);
  font-size: var(--text-sm);
}
.end {
  padding: 0;
  border: 0;
  background: none;
  color: var(--muted);
  font: inherit;
  cursor: pointer;
}
.end:hover,
.end.armed {
  color: var(--danger);
}
.others {
  margin-left: calc(-1 * var(--space-3));
}
</style>
