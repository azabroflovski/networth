<script setup lang="ts">
import SettingsIntro from "./SettingsIntro.vue";
import UiTextField from "@/ui/UiTextField.vue";
import UiButton from "@/ui/UiButton.vue";
import { ref } from "vue";
import { createTag, deleteTag, renameTag } from "@/workspace/tags";
import { store } from "@/workspace/store";
import { t } from "@/lib/i18n";
import { failedToSave } from "@/app/notice";
import UiInlineText from "@/ui/UiInlineText.vue";
import UiConfirm from "@/ui/UiConfirm.vue";
import UiLineList from "@/ui/UiLineList.vue";
import UiLineItem from "@/ui/UiLineItem.vue";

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
  <SettingsIntro>{{ t("settings.tags_hint") }}</SettingsIntro>
  <UiLineList class="tags">
    <UiLineItem v-for="tag in store.tags" :key="tag.id">
      <UiInlineText :value="tag.name" @save="(n) => renameTag(tag.id, n).catch(failedToSave)" />
      <UiConfirm v-slot="{ armed, bind }" @confirm="deleteTag(tag.id).catch(failedToSave)">
        <UiButton variant="quiet" size="sm" class="delete" v-bind="bind">
          {{ armed ? t("settings.delete_tag_confirm") : t("edit.delete") }}
        </UiButton>
      </UiConfirm>
    </UiLineItem>
    <UiLineItem>
      <UiTextField
        v-model="name"
        size="sm"
        class="new-input"
        :placeholder="t('settings.new_tag')"
        @keydown.enter.prevent="add"
      />
    </UiLineItem>
  </UiLineList>
</template>

<style scoped>
.tags {
  max-width: 480px;
}
/* Seen on its row's hover, or while asking. */
.delete {
  opacity: 0;
}
li:hover .delete,
.delete:focus-visible,
.delete.armed {
  opacity: 1;
}
</style>
