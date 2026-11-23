import { onMounted, onUnmounted, ref } from "vue";
import { onBeforeRouteLeave } from "vue-router";
import { ApiError } from "@/lib/api/client";
import type { Transaction } from "@/lib/api/types";
import { errorText, t } from "@/lib/i18n";
import { sumDecimals } from "@/lib/money";
import { ask } from "@/ui/confirm";
import { type PostInput, postMany } from "@/workspace/transactions";
import { categoryName } from "./options";
import { accountById, currencyOf } from "./targets";

// Operations typed in a row and sent together (Shift+Enter puts an entry
// here, Enter sends all). Nothing is written until the queue is sent; the
// keys are made as an entry is queued, so sending again posts nothing twice.
export type Queued = {
  input: PostInput & { idempotency_key: string };
  title: string;
  target: string;
  amount: string;
  currency: string;
  error: string | null;
};

const accountName = (id: string) => accountById(id)?.name ?? "";

// How a queued operation reads in the list under the form.
function viewOf(input: PostInput): Omit<Queued, "input" | "error"> {
  const view = (source: string, target: string, amount: string) => ({
    title: input.description ?? t(`type.${input.type}`),
    target,
    amount: input.type === "income" ? amount : `-${amount}`,
    currency: currencyOf(source) ?? "",
  });
  switch (input.type) {
    case "expense":
    case "income": {
      const names = input.lines.map((l) => categoryName(l.category_id)).filter(Boolean);
      const total = sumDecimals(input.lines.map((l) => l.amount));
      return view(input.account_id, names.join(", "), total);
    }
    case "transfer":
      return view(input.from_account_id, accountName(input.to_account_id), input.amount);
    case "exchange":
      return view(input.from_account_id, accountName(input.to_account_id), input.from_amount);
  }
}

export function useEntryQueue() {
  const queue = ref<Queued[]>([]);

  function add(input: PostInput) {
    queue.value.push({
      input: { ...input, idempotency_key: crypto.randomUUID() },
      ...viewOf(input),
      error: null,
    });
  }

  // All or none; errors come keyed transactions.<index>.<field> and are said
  // by the entry they belong to.
  async function send(): Promise<Transaction[]> {
    for (const item of queue.value) item.error = null;
    try {
      const posted = await postMany(queue.value.map((item) => item.input));
      queue.value = [];
      return posted;
    } catch (error) {
      if (error instanceof ApiError)
        for (const [field, detail] of Object.entries(error.fields)) {
          const item = queue.value[Number(/^transactions\.(\d+)\./.exec(field)?.[1])];
          if (item && !item.error) item.error = errorText(detail.code);
        }
      throw error;
    }
  }

  // Leaving the page drops the queue: ask first; closing the tab, the
  // browser asks.
  onBeforeRouteLeave(
    () =>
      queue.value.length === 0 ||
      ask({
        title: t("entry.queue_leave_title"),
        text: t("entry.queue_leave", { count: queue.value.length }),
        confirm: t("entry.queue_leave_confirm"),
        cancel: t("entry.queue_stay"),
        danger: true,
      }),
  );
  function onBeforeUnload(event: BeforeUnloadEvent) {
    if (queue.value.length) event.preventDefault();
  }
  onMounted(() => window.addEventListener("beforeunload", onBeforeUnload));
  onUnmounted(() => window.removeEventListener("beforeunload", onBeforeUnload));

  return { queue, add, send };
}
