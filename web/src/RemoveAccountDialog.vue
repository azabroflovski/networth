<script setup lang="ts">
import { computed, ref, watch } from "vue";
import type { Account, AccountRemoval } from "@/api/types";
import { accountRemoval, deleteAccount, exponentOf, store, updateAccount } from "@/data";
import { t } from "@/i18n";
import { showError } from "@/notice";
import UiBadge from "@/ui/UiBadge.vue";
import UiButton from "@/ui/UiButton.vue";
import UiDialog from "@/ui/UiDialog.vue";
import UiMoney from "@/ui/UiMoney.vue";
import UiSelect from "@/ui/UiSelect.vue";
import { accountLabel } from "@/operations/options";
import UiTextField from "@/ui/UiTextField.vue";

// Removing an account with history: what becomes of its operations is the
// person's choice, made with the consequences in view. Archiving comes first
// and keeps everything; moving keeps the other accounts as they are;
// deleting changes them and asks for the account's name.
const props = defineProps<{ account: Account; removal: AccountRemoval }>();
const open = defineModel<boolean>("open", { default: false });
const emit = defineEmits<{ deleted: [] }>();

type Way = "archive" | "move" | "delete";
// An archived account has nothing left to archive: moving comes first then.
const archived = !!props.account.archived_at;
const target = ref<string>();
const confirm = ref("");
const between = ref<AccountRemoval | null>(null);
const saving = ref(false);

// Where the operations can go: their entries keep currency and kind, and a
// person's debts stay with the person.
const targets = computed(() =>
  store.accounts
    .filter(
      (a) =>
        a.id !== props.account.id &&
        a.currency === props.account.currency &&
        a.kind === props.account.kind &&
        !a.archived_at &&
        !a.person_id &&
        !props.account.person_id,
    )
    .map((a) => ({ value: a.id, label: accountLabel(a) })),
);
const way = ref<Way>(archived ? (targets.value.length ? "move" : "delete") : "archive");
const targetName = computed(() => {
  const a = store.accounts.find((x) => x.id === target.value);
  return a ? accountLabel(a) : "";
});

watch(target, async (id) => {
  between.value = id ? await accountRemoval(props.account.id, id).catch(() => null) : null;
});

const ready = computed(() => {
  if (way.value === "move") return !!target.value;
  if (way.value === "delete") return confirm.value === props.account.name;
  return true;
});

const fail = (e: unknown) => showError(e, (code) => t("error.save", { code }));

async function apply() {
  if (!ready.value || saving.value) return;
  saving.value = true;
  try {
    if (way.value === "archive") {
      await updateAccount(props.account.id, { archived: true });
      open.value = false;
      return;
    }
    await deleteAccount(
      props.account.id,
      way.value === "move"
        ? { operations: "move", to_account_id: target.value! }
        : { operations: "delete", confirm: confirm.value },
    );
    open.value = false;
    emit("deleted");
  } catch (e) {
    fail(e);
  } finally {
    saving.value = false;
  }
}

const exponent = computed(() => exponentOf(props.account.currency));
</script>

<template>
  <UiDialog v-model:open="open" :title="t('removal.title', { name: account.name })" wide>
    <form class="removal" @submit.prevent="apply">
      <p class="summary">
        {{ t("removal.summary", { operations: removal.operations, recurring: removal.recurring }) }}
        ·
        {{ t("removal.balance") }}
        <UiMoney :value="removal.balance" :currency="removal.currency" :exponent="exponent" />
      </p>

      <div class="ways" role="radiogroup">
        <label v-if="!archived" class="way" :class="{ on: way === 'archive' }">
          <input v-model="way" type="radio" value="archive" />
          <span class="way-body">
            <span class="way-title">
              {{ t("removal.archive") }}
              <UiBadge variant="strong">{{ t("removal.recommended") }}</UiBadge>
            </span>
            <span class="way-text">{{ t("removal.archive_text") }}</span>
          </span>
        </label>

        <label class="way" :class="{ on: way === 'move', off: !targets.length }">
          <input v-model="way" type="radio" value="move" :disabled="!targets.length" />
          <span class="way-body">
            <span class="way-title">{{ t("removal.move") }}</span>
            <span class="way-text">
              {{
                targets.length
                  ? t("removal.move_text")
                  : t("removal.move_none", { currency: account.currency })
              }}
            </span>
            <template v-if="way === 'move'">
              <UiSelect
                v-model="target"
                :options="targets"
                :placeholder="t('removal.move_to')"
                class="target"
              />
              <span v-if="target" class="way-text">
                {{ t("removal.move_result", { name: targetName }) }}
                <template v-if="between?.between">
                  {{ t("removal.move_between", { count: between.between }) }}
                </template>
              </span>
            </template>
          </span>
        </label>

        <label class="way danger" :class="{ on: way === 'delete' }">
          <input v-model="way" type="radio" value="delete" />
          <span class="way-body">
            <span class="way-title">{{ t("removal.delete") }}</span>
            <span class="way-text">{{ t("removal.delete_text") }}</span>
            <template v-if="way === 'delete'">
              <span v-if="removal.affected.length" class="affected">
                {{ t("removal.affected") }}
                <span v-for="a in removal.affected" :key="a.account_id" class="affected-item">
                  {{ a.name }}
                  <UiMoney
                    :value="a.change"
                    :currency="a.currency"
                    :exponent="exponentOf(a.currency)"
                    signed
                  />
                </span>
              </span>
              <span class="way-text">{{ t("removal.confirm", { name: account.name }) }}</span>
              <UiTextField v-model="confirm" :placeholder="account.name" class="confirm" />
            </template>
          </span>
        </label>
      </div>

      <div class="actions">
        <UiButton @click="open = false">{{ t("edit.cancel") }}</UiButton>
        <UiButton
          type="submit"
          :variant="way === 'delete' ? 'danger' : 'primary'"
          :disabled="!ready || saving"
        >
          {{ t(`removal.do_${way}`) }}
        </UiButton>
      </div>
    </form>
  </UiDialog>
</template>

<style scoped>
.removal {
  display: flex;
  flex-direction: column;
  gap: var(--space-4);
}
.summary {
  margin: 0;
  color: var(--muted);
}
.ways {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}
.way {
  display: flex;
  gap: var(--space-3);
  align-items: flex-start;
  padding: var(--space-3);
  border: 1px solid var(--rule);
  border-radius: var(--radius);
  cursor: pointer;
}
.way:hover {
  border-color: var(--rule-strong);
}
.way.on {
  border-color: var(--accent);
}
.way.danger.on {
  border-color: var(--danger);
}
.way.off {
  cursor: default;
  opacity: 0.6;
}
.way input {
  margin-top: 3px;
}
.way-body {
  display: flex;
  flex: 1;
  flex-direction: column;
  gap: var(--space-2);
  min-width: 0;
}
.way-title {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  font-weight: 500;
}
.danger .way-title {
  color: var(--danger);
}
.way-text {
  color: var(--muted);
  font-size: var(--text-sm);
}
.affected {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-1) var(--space-3);
  font-size: var(--text-sm);
}
.affected-item {
  display: inline-flex;
  gap: var(--space-1);
  font-weight: 500;
}
.target,
.confirm {
  max-width: 320px;
}
.actions {
  display: flex;
  justify-content: flex-end;
  gap: var(--space-2);
}
</style>
