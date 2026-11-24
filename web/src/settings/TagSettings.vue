<script setup lang="ts">
import { ref } from "vue";
import { createTag, deleteTag, renameTag } from "@/workspace/tags";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import { failedToSave } from "@/app/notice";
import UiInlineText from "@/ui/UiInlineText.vue";
import UiConfirm from "@/ui/UiConfirm.vue";

const name = ref("");

async function add() {
  const value = name.value.trim();
  if (!value) return;
  try {
    await createTag(value);
    name.value = "";
  } catch (e) {
    failedToSave(e);
  }
}
</script>

<template>
  <p class="hint">{{ t("settings.tags_hint") }}</p>
  <ul>
    <li v-for="tag in store.tags" :key="tag.id">
      <UiInlineText :value="tag.name" @save="(n) => renameTag(tag.id, n).catch(failedToSave)" />
      <UiConfirm v-slot="{ armed, bind }" @confirm="deleteTag(tag.id).catch(failedToSave)">
        <button type="button" class="delete" v-bind="bind">
          {{ armed ? t("settings.delete_tag_confirm") : t("edit.delete") }}
        </button>
      </UiConfirm>
    </li>
    <li>
      <input
        v-model="name"
        class="new-input"
        :placeholder="t('settings.new_tag')"
        @keydown.enter.prevent="add"
      />
    </li>
  </ul>
</template>

<style scoped>
.hint {
  margin: 0 0 var(--space-3);
  color: var(--muted);
}
ul {
  max-width: 480px;
  margin: 0;
  padding: 0;
  list-style: none;
}
li {
  display: flex;
  align-items: center;
  justify-content: space-between;
  min-height: 34px;
  border-bottom: 1px solid var(--rule);
}
li:last-child {
  border-bottom: 0;
}
.delete {
  padding: 2px var(--space-2);
  border: 0;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  font-size: var(--text-sm);
  cursor: pointer;
  opacity: 0;
}
li:hover .delete,
.delete:focus-visible,
.delete.armed {
  opacity: 1;
}
.delete:hover,
.delete.armed {
  color: var(--danger);
}
.new-input {
  width: 100%;
  height: 28px;
  padding: 0;
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  outline: none;
}
.new-input::placeholder {
  color: var(--muted);
}
</style>
