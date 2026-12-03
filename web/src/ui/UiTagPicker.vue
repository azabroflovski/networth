<script setup lang="ts">
import { PhCheck, PhPlus, PhTag } from "@phosphor-icons/vue";
import {
  ListboxContent,
  ListboxFilter,
  ListboxItem,
  ListboxItemIndicator,
  ListboxRoot,
  PopoverContent,
  PopoverPortal,
  PopoverRoot,
  PopoverTrigger,
} from "reka-ui";
import { computed, ref, useAttrs, watch } from "vue";
import { t } from "@/lib/i18n";

const props = defineProps<{
  tags: { id: string; name: string }[];
  create: (name: string) => Promise<string>;
  disabled?: boolean;
  // Shown next to the icon while no tag is chosen.
  placeholder?: string;
  // Words in place of the icon while no tag is chosen ("+ добавить тег").
  add?: string;
}>();
const model = defineModel<string[]>({ required: true });
// class and style place it (they go on its root); the rest reach the button.
defineOptions({ inheritAttrs: false });
const attrs = useAttrs();
const own = computed(() => {
  const { class: _c, style: _s, ...rest } = attrs;
  return rest;
});
const emit = defineEmits<{ close: [ids: string[]] }>();

const open = ref(false);
const search = ref("");
const selected = ref<string[]>([...model.value]);

watch(open, (value) => {
  if (value) {
    selected.value = [...model.value];
    search.value = "";
  } else {
    model.value = selected.value;
    emit("close", selected.value);
  }
});

const names = computed(() =>
  model.value.map((id) => props.tags.find((tag) => tag.id === id)?.name).filter(Boolean),
);
const visible = computed(() => {
  const term = search.value.trim().toLowerCase();
  return term ? props.tags.filter((tag) => tag.name.toLowerCase().includes(term)) : props.tags;
});
const canCreate = computed(() => {
  const term = search.value.trim().toLowerCase();
  return term && !props.tags.some((tag) => tag.name.toLowerCase() === term);
});

function onEnter(event: KeyboardEvent) {
  if (!canCreate.value || visible.value.length) return;
  event.preventDefault();
  createTag();
}

async function createTag() {
  const id = await props.create(search.value.trim());
  selected.value = [...selected.value, id];
  search.value = "";
}
</script>

<template>
  <span class="ui-tag-picker" :class="[attrs.class, { empty: !names.length }]" :style="attrs.style">
    <PopoverRoot v-model:open="open">
      <PopoverTrigger
        v-bind="own"
        class="tag-trigger"
        :disabled="disabled"
        v-tip="names.length ? undefined : t('tags.title')"
        @click.stop
      >
        <template v-if="names.length">
          <span v-for="name in names" :key="name" class="tag">#{{ name }}</span>
        </template>
        <template v-else-if="add">{{ add }}</template>
        <template v-else><PhTag />{{ placeholder }}</template>
      </PopoverTrigger>
      <PopoverPortal>
        <PopoverContent class="ui-tags-content" side="bottom" align="start" :side-offset="4">
          <ListboxRoot v-model="selected" multiple>
            <ListboxFilter
              v-model="search"
              auto-focus
              class="ui-tags-search"
              :placeholder="t('tags.search')"
              @keydown.enter="onEnter"
            />
            <ListboxContent class="ui-tags-list">
              <ListboxItem
                v-for="tag in visible"
                :key="tag.id"
                :value="tag.id"
                class="ui-tags-item"
              >
                <span>{{ tag.name }}</span>
                <ListboxItemIndicator><PhCheck /></ListboxItemIndicator>
              </ListboxItem>
            </ListboxContent>
          </ListboxRoot>
          <button v-if="canCreate" type="button" class="ui-tags-create" @click="createTag">
            <PhPlus /> {{ t("tags.create", { name: search.trim() }) }}
          </button>
          <p v-if="!tags.length && !canCreate" class="ui-tags-empty">{{ t("tags.empty") }}</p>
        </PopoverContent>
      </PopoverPortal>
    </PopoverRoot>
  </span>
</template>

<style scoped>
.ui-tag-picker {
  display: inline-flex;
  min-width: 0;
  max-width: 100%;
}
.tag-trigger {
  display: inline-flex;
  flex-wrap: nowrap;
  align-items: center;
  gap: var(--space-1);
  max-width: 100%;
  overflow: hidden;
  padding: 2px var(--space-1);
  border: 1px solid transparent;
  border-radius: var(--radius);
  background: none;
  color: var(--muted);
  font: inherit;
  font-size: var(--text-sm);
  cursor: pointer;
}
.tag-trigger:hover:not(:disabled) {
  background: var(--inline-hover);
  box-shadow: var(--inline-hover-frame);
  color: var(--fg);
}
.tag-trigger[data-state="open"] {
  background: var(--field);
  color: var(--fg);
}
.tag-trigger:disabled {
  cursor: default;
}
.tag {
  white-space: nowrap;
}
</style>

<style>
/* Unscoped: content is portalled to body. */
.ui-tags-content {
  z-index: 30;
  width: 240px;
  padding: var(--space-1);
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  color: var(--fg);
  font-size: var(--text);
  box-shadow: var(--surface-shadow);
}
.ui-tags-search {
  width: 100%;
  height: var(--control-h);
  padding: 0 var(--space-2);
  margin-bottom: var(--space-1);
  border: 0;
  border-bottom: 1px solid var(--rule);
  background: none;
  color: inherit;
  font: inherit;
  outline: none;
}
.ui-tags-list {
  max-height: 240px;
  overflow: auto;
}
.ui-tags-item {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 5px var(--space-2);
  border-radius: 3px;
  cursor: default;
  outline: none;
}
.ui-tags-item[data-highlighted] {
  background: var(--hover);
}
.ui-tags-create {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  width: 100%;
  padding: 5px var(--space-2);
  border: 0;
  border-radius: 3px;
  background: none;
  color: inherit;
  font: inherit;
  text-align: left;
  cursor: pointer;
}
.ui-tags-create:hover {
  background: var(--hover);
}
.ui-tags-empty {
  margin: 0;
  padding: var(--space-2);
  color: var(--muted);
}
</style>
