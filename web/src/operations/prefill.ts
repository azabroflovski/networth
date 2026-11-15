import { ref } from "vue";
import type { EntryForm } from "./form";

// What the entry form opens filled with, when something else (the ⌘K
// palette) starts an operation: taken by the operations page as it opens it.
export const entryPrefill = ref<Partial<EntryForm> | null>(null);
