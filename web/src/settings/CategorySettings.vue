<script setup lang="ts">
import { PhPlus } from "@phosphor-icons/vue";
import { computed, nextTick, ref } from "vue";
import { useRouter } from "vue-router";
import type { Category } from "@/lib/api/types";
import { createCategory, updateCategory } from "@/workspace/categories";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import { failedToSave } from "@/app/notice";
import UiButton from "@/ui/UiButton.vue";
import UiTextField from "@/ui/UiTextField.vue";
import UiInlineText from "@/ui/UiInlineText.vue";
import UiTabs from "@/ui/UiTabs.vue";
import UiConfirm from "@/ui/UiConfirm.vue";

const showArchived = ref(false);

const tree = (kind: Category["kind"]) => {
  const visible = store.categories.filter(
    (c) => c.kind === kind && (showArchived.value || !c.archived_at),
  );
  return visible
    .filter((c) => c.parent_id === null)
    .map((parent) => ({ parent, children: visible.filter((c) => c.parent_id === parent.id) }));
};
const groups = computed(() => [
  { kind: "expense" as const, title: t("target.expenses"), items: tree("expense") },
  { kind: "income" as const, title: t("target.income"), items: tree("income") },
]);
// One kind at a time, expenses first: a list to read, not two side by side.
const showing = ref<Category["kind"]>("expense");
const kinds = computed(() =>
  groups.value.map((g) => ({ value: g.kind, label: `${g.title} · ${g.items.length}` })),
);
const shown = computed(() => groups.value.filter((g) => g.kind === showing.value));
const archivedCount = computed(() => store.categories.filter((c) => c.archived_at).length);

const adding = ref<{ kind: Category["kind"]; parentId: string | null } | null>(null);
const name = ref("");

async function startAdding(kind: Category["kind"], parentId: string | null) {
  adding.value = { kind, parentId };
  name.value = "";
  await nextTick();
  document.querySelector<HTMLInputElement>(".new-category input")?.focus();
}

async function add() {
  const target = adding.value;
  const value = name.value.trim();
  if (!target || !value) return (adding.value = null);
  try {
    await createCategory(value, target.kind, target.parentId);
    name.value = "";
  } catch (e) {
    failedToSave(e);
  }
}

// A category's own page: its months, its limit. Leaving settings closes them.
const router = useRouter();
const open = (id: string) => router.push({ name: "category", params: { id } });
</script>

<template>
  <div class="head">
    <UiTabs v-model="showing" :options="kinds" />
    <UiButton class="add" @click="startAdding(showing, null)"
      ><PhPlus /> {{ t("settings.category") }}</UiButton
    >
  </div>
  <div class="list">
    <div v-for="group in shown" :key="group.kind">
      <ul>
        <!-- A new category goes in at the top, where the button is. -->
        <li v-if="adding?.kind === group.kind && adding.parentId === null" class="new-category">
          <UiTextField
            v-model="name"
            size="sm"
            class="new-input"
            :placeholder="t('settings.new_category')"
            @keydown.enter.prevent="add"
            @keydown.esc="adding = null"
            @blur="adding = null"
          />
        </li>
        <template v-for="{ parent, children } in group.items" :key="parent.id">
          <li :class="{ archived: parent.archived_at }">
            <UiInlineText
              :value="parent.name"
              @save="(n) => updateCategory(parent.id, { name: n }).catch(failedToSave)"
            />
            <span class="actions">
              <UiButton variant="quiet" size="sm" @click="open(parent.id)">
                {{ t("settings.open_category") }}
              </UiButton>
              <UiButton variant="quiet" size="sm" @click="startAdding(group.kind, parent.id)">
                {{ t("settings.add_sub") }}
              </UiButton>
              <UiButton
                variant="quiet"
                size="sm"
                v-if="parent.archived_at"
                @click="updateCategory(parent.id, { archived: false }).catch(failedToSave)"
              >
                {{ t("settings.unarchive") }}
              </UiButton>
              <UiConfirm
                v-else
                v-slot="{ armed, bind }"
                @confirm="updateCategory(parent.id, { archived: true }).catch(failedToSave)"
              >
                <UiButton variant="quiet" size="sm" v-bind="bind">
                  {{ armed ? t("settings.archive_confirm") : t("settings.archive") }}
                </UiButton>
              </UiConfirm>
            </span>
          </li>
          <li
            v-for="child in children"
            :key="child.id"
            class="child"
            :class="{ archived: child.archived_at }"
          >
            <UiInlineText
              :value="child.name"
              @save="(n) => updateCategory(child.id, { name: n }).catch(failedToSave)"
            />
            <span class="actions">
              <UiButton variant="quiet" size="sm" @click="open(child.id)">
                {{ t("settings.open_category") }}
              </UiButton>
              <UiButton
                variant="quiet"
                size="sm"
                v-if="child.archived_at"
                @click="updateCategory(child.id, { archived: false }).catch(failedToSave)"
              >
                {{ t("settings.unarchive") }}
              </UiButton>
              <UiConfirm
                v-else
                v-slot="{ armed, bind }"
                @confirm="updateCategory(child.id, { archived: true }).catch(failedToSave)"
              >
                <UiButton variant="quiet" size="sm" v-bind="bind">
                  {{ armed ? t("settings.archive_confirm") : t("settings.archive") }}
                </UiButton>
              </UiConfirm>
            </span>
          </li>
          <li v-if="adding?.parentId === parent.id" class="child new-category">
            <UiTextField
              v-model="name"
              size="sm"
              class="new-input"
              :placeholder="t('settings.new_sub')"
              @keydown.enter.prevent="add"
              @keydown.esc="adding = null"
              @blur="adding = null"
            />
          </li>
        </template>
      </ul>
    </div>
  </div>
  <UiButton v-if="archivedCount" variant="quiet" @click="showArchived = !showArchived">
    {{
      showArchived
        ? t("settings.hide_archived")
        : t("settings.show_archived", { count: archivedCount })
    }}
  </UiButton>
</template>

<style scoped>
.head {
  display: flex;
  align-items: flex-end;
  justify-content: space-between;
  gap: var(--space-3);
  max-width: 560px;
  margin-bottom: var(--space-3);
  border-bottom: 1px solid var(--rule);
}
.add {
  margin-bottom: var(--space-1);
}
.list {
  max-width: 560px;
}
ul {
  margin: 0;
  padding: 0;
  list-style: none;
}
li {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  min-height: 34px;
  border-bottom: 1px solid var(--rule);
}
li:last-child {
  border-bottom: 0;
}
li.child {
  padding-left: var(--space-5);
}
li.archived {
  color: var(--muted);
  text-decoration: line-through;
}
.actions {
  display: flex;
  gap: var(--space-1);
  opacity: 0;
}
li:hover .actions,
.actions:focus-within {
  opacity: 1;
}
/* Under the names: its text where theirs is. */
.new-input {
  margin-left: calc(-1 * var(--space-2));
}
</style>
