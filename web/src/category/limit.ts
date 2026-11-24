import { nextTick, ref } from "vue";
import { ask } from "@/ui/confirm";
import { setBudget } from "@/workspace/categories";
import { t } from "@/lib/i18n";
import { isZero } from "@/lib/money";
import { failedToSave } from "@/app/notice";

type Target = { id: string; name: string; limit?: string | null };

// A category's monthly limit set, changed or ended in place, from `month`
// on, in `currency`; `reload` brings the page up to date after. The field
// is the page's (with the class "limit-field"); Enter saves, Escape leaves,
// an empty or zero amount saves nothing; ending asks first.
export function useLimitEditor(options: {
  currency: () => string;
  month: () => string;
  reload: () => Promise<unknown>;
}) {
  // What is being set; `picked` when it was chosen to get a limit and may
  // have no row of its own yet.
  const editing = ref<{ id: string; name: string; picked: boolean } | null>(null);
  const amount = ref<string | null>(null);

  async function start(target: Target, picked = false) {
    editing.value = { id: target.id, name: target.name, picked };
    amount.value = target.limit ?? null;
    await nextTick();
    document.querySelector<HTMLInputElement>(".limit-field input")?.select();
  }

  async function save() {
    const current = editing.value;
    editing.value = null;
    if (!current || !amount.value || isZero(amount.value)) return;
    await write(current.id, amount.value);
  }

  async function end(id: string) {
    const sure = await ask({
      title: t("category.end_title"),
      text: t("category.end_text"),
      confirm: t("category.end"),
    });
    if (sure) await write(id, "0");
  }

  async function write(id: string, value: string) {
    try {
      await setBudget(id, options.currency(), value, options.month());
      await options.reload();
    } catch (e) {
      failedToSave(e);
    }
  }

  function onKey(event: KeyboardEvent) {
    if (event.key === "Enter") {
      event.preventDefault();
      save();
    } else if (event.key === "Escape") {
      editing.value = null;
    }
  }

  return { editing, amount, start, save, end, onKey };
}
