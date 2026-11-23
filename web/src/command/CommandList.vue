<script setup lang="ts">
import { PhMagnifyingGlass } from "@phosphor-icons/vue";
import { useCommand } from "./command";
import CommandResults from "./CommandResults.vue";
import { example, t } from "@/lib/i18n";

// The ⌘K window's field and what it offers; empty, it lists something to
// start with.
const emit = defineEmits<{ done: [] }>();

const { query, active, shown, rows, nothing, run, onKey } = useCommand(() => emit("done"));
const tipExample = example("write_expense");
</script>

<template>
  <div class="command" @keydown="onKey">
    <label class="palette-search">
      <PhMagnifyingGlass class="palette-icon" />
      <input
        v-model="query"
        :placeholder="t('palette.placeholder')"
        :aria-label="t('palette.title')"
        role="combobox"
        aria-expanded="true"
        aria-controls="palette-list"
        :aria-activedescendant="shown.length ? `palette-option-${active}` : undefined"
        autocomplete="off"
        spellcheck="false"
      />
    </label>
    <CommandResults
      :rows="rows"
      :active="active"
      :nothing="nothing"
      @run="run"
      @hover="active = $event"
    />
    <p v-if="!query.trim()" class="palette-tip">{{ t("palette.tip", { example: tipExample }) }}</p>
  </div>
</template>

<style>
/* Unscoped: content is portalled to body. */
.palette-search {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  padding: 0 var(--space-4);
  border-bottom: 1px solid var(--rule);
}
.palette-icon {
  flex: none;
  color: var(--muted);
}
.palette-search input {
  flex: 1;
  min-width: 0;
  height: 48px;
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  font-size: var(--text-lg);
  outline: none;
}
.palette-tip {
  margin: 0;
  padding: var(--space-2) var(--space-4);
  border-top: 1px solid var(--rule);
  color: var(--muted);
  font-size: var(--text-sm);
}
</style>
