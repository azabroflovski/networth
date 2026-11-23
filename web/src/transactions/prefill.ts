import { nextTick, type Ref, ref, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import { router } from "@/router";
import type EntryFormView from "./EntryForm.vue";
import type { EntryForm, EntryKind } from "./form";
import { KINDS } from "./form";

// What the entry form opens filled with, when something else (the ⌘K
// palette) starts an operation: taken by the page as it opens it.
export const entryPrefill = ref<Partial<EntryForm> | null>(null);

// Opens the entry form on the operations page, filled if given.
export function openEntry(kind?: EntryKind, prefill?: Partial<EntryForm>) {
  entryPrefill.value = prefill ?? null;
  router.push({ name: "transactions", query: { entry: kind ?? "new" } });
}

// ?entry=new (or a kind: ?entry=income) opens the page's entry form.
export function useEntryQuery(form: Ref<InstanceType<typeof EntryFormView> | undefined>) {
  const route = useRoute();
  const nav = useRouter();
  watch(
    () => route.query.entry,
    async (value) => {
      const kind = KINDS.find((k) => k === value);
      if (value !== "new" && !kind) return;
      const { entry: _, ...query } = route.query;
      await nav.replace({ query });
      await nextTick();
      form.value?.open(kind, entryPrefill.value ?? {});
      entryPrefill.value = null;
    },
    { immediate: true },
  );
}
