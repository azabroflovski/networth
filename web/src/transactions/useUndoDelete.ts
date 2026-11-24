import { onUnmounted, ref } from "vue";
import type { Transaction } from "@/lib/api/types";
import { failedToSave } from "@/app/notice";
import { remove } from "@/workspace/transactions";

// A deleted row disappears at once; the deletion is sent only when the undo
// window closes, or another row is deleted, or the list goes away.
export function useUndoDelete(ms = 5000) {
  const pending = ref<{ tx: Transaction; timer: ReturnType<typeof setTimeout> } | null>(null);

  function flush() {
    if (!pending.value) return;
    clearTimeout(pending.value.timer);
    const { tx } = pending.value;
    pending.value = null;
    remove(tx).catch(failedToSave);
  }

  function removeLater(tx: Transaction) {
    flush();
    pending.value = { tx, timer: setTimeout(flush, ms) };
  }

  function undo() {
    if (pending.value) clearTimeout(pending.value.timer);
    pending.value = null;
  }

  onUnmounted(flush);
  return { pending, removeLater, undo };
}
