import { computed, ref, watch } from "vue";
import type { DuePayment } from "@/lib/api/types";
import { payRecurring, skipRecurring, unskipRecurring } from "@/workspace/recurring";
import { personAccount } from "@/workspace/people";
import { post, remove } from "@/workspace/transactions";
import { t } from "@/lib/i18n";
import { typedAmount } from "@/lib/money";
import { failedToSave, showInfo } from "@/app/notice";
import { noteUse } from "@/command/palette";
import { dueTitle } from "@/recurring/targets";
import {
  type Changes,
  type Hints,
  type Kind,
  accountChoices,
  accountOf,
  amountIn,
  draftFrom,
  missing,
  pickAccount,
  stepChoice,
  toInput,
  toOpen,
  unsure,
} from "./draft";
import { fromWords } from "./kinds/expense";
import { context, hintsFor, known } from "./sources";
import { groupAmount, read } from "./text";

// The field's state and what it does: the text, what the person changed by
// hand and what the server learnt about the description; the draft follows
// from them. A draft exists once the text has an amount, or a kind was
// picked; it is shown whole and confirmed before it is recorded. The
// component only shows this and routes the keys.
export function useComposer() {
  const text = ref("");
  const changes = ref<Changes>({});
  const written = computed(() => read(text.value, known(), !!changes.value.kind));

  // Hints for the description, asked after a pause in typing; an answer for
  // older text is dropped.
  const learnt = ref<{ description: string; hints: Hints } | null>(null);
  let pause: ReturnType<typeof setTimeout> | undefined;
  watch(
    () => written.value.description,
    (description) => {
      clearTimeout(pause);
      if (description.length < 2) return;
      pause = setTimeout(async () => {
        const guess = fromWords(description, context()) ?? {};
        const hints = await hintsFor(description, guess).catch(() => null);
        if (hints && description === written.value.description)
          learnt.value = { description, hints };
      }, 200);
    },
  );
  const hints = computed(() =>
    learnt.value?.description === written.value.description ? learnt.value.hints : null,
  );

  const draft = computed(() =>
    written.value.amount || changes.value.kind
      ? draftFrom(written.value, hints.value, changes.value, context())
      : null,
  );
  const lacking = computed(() => (draft.value ? missing(draft.value, context()) : []));

  // A payment due, paid from the field: the draft starts as its template
  // says (what, where, the amount if it is fixed, the day) and records as
  // that payment, so it is marked paid. Only the amount and the day change;
  // what the template is stays.
  const paying = ref<DuePayment | null>(null);

  // Changes and a payment hold while there is a draft; without one they go.
  watch(
    () => !!draft.value,
    (has) => {
      if (has) return;
      changes.value = {};
      paying.value = null;
    },
  );

  const change = (more: Changes) => (changes.value = { ...changes.value, ...more });
  const start = (kind: Kind) => (changes.value = { kind });
  function clear() {
    text.value = "";
    changes.value = {};
    paying.value = null;
  }
  const write = (whole: string) => (text.value = groupAmount(whole, known()));

  function pay(due: DuePayment) {
    const r = due.recurring;
    const title = dueTitle(due);
    write(r.amount ? `${title} ${typedAmount(r.amount)}` : `${title} `);
    changes.value = {
      kind: r.type,
      ...(r.type === "transfer"
        ? { fromId: r.account_id, toId: r.to_account_id ?? undefined }
        : { accountId: r.account_id, categoryId: r.category_id ?? null }),
      date: due.due_on < context().today ? due.due_on : context().today,
    };
    paying.value = due;
  }

  // The accounts under the draft, picked with the arrows: the list opens by
  // itself when the choice is not sure, by ↓ otherwise, and closes on Esc.
  // A pick changes the account at once. A payment keeps its account.
  const picking = ref<boolean | null>(null);
  watch(text, () => (picking.value = null));
  const confirming = ref(false);
  const choices = computed(() =>
    draft.value && !confirming.value && !paying.value ? accountChoices(draft.value, context()) : [],
  );
  const choosing = computed(
    () => choices.value.length > 1 && (picking.value ?? (!!draft.value && unsure(draft.value))),
  );
  const picked = computed(() => {
    const d = draft.value;
    return d ? choices.value.findIndex((c) => c.accountId === accountOf(d)) : -1;
  });
  function pick(accountId: string, keepOpen = true) {
    if (!draft.value) return;
    change(pickAccount(draft.value, accountId));
    picking.value = keepOpen;
  }
  function step(by: number) {
    const n = choices.value.length;
    if (n < 2) return;
    if (!choosing.value) picking.value = true;
    else pick(choices.value[stepChoice(picked.value, by, n)]!.accountId);
  }
  const closeChoices = () => (picking.value = false);

  // What Enter will record is shown first and confirmed; any change to the
  // text or the draft takes the confirmation back, so what is recorded is
  // always what was shown.
  watch([text, changes], () => (confirming.value = false));
  function confirm() {
    if (draft.value && !lacking.value.length) confirming.value = true;
  }

  // Records the draft, opening first what it needs (a person's account in
  // the currency of a debt), then empties the field; a moment to take it
  // back follows.
  let saving = false;
  async function record() {
    const d = draft.value;
    if (!d || lacking.value.length || saving) return;
    saving = true;
    try {
      const open = toOpen(d, context());
      if (open) await personAccount(open.personId, open.currency);
      const input = toInput(d, context());
      if (!input) return;
      const tx = paying.value
        ? await payRecurring(paying.value, {
            amount: amountIn(d, context()) ?? undefined,
            occurred_on: d.date,
          })
        : await post(input);
      noteUse(`write:${input.type}`);
      clear();
      showInfo(t("home.saved", { title: tx.description ?? t(`type.${d.kind}`) }), {
        label: t("toast.undo"),
        run: () => remove(tx).catch(failedToSave),
      });
    } catch (e) {
      failedToSave(e);
    } finally {
      saving = false;
    }
  }

  // The payment skipped this time instead, with a moment to take it back.
  async function skip() {
    const due = paying.value;
    if (!due) return;
    try {
      await skipRecurring(due);
      clear();
      showInfo(t("due.skipped", { title: dueTitle(due) }), {
        label: t("toast.undo"),
        run: () => unskipRecurring(due.recurring, due.due_on).catch(failedToSave),
      });
    } catch (e) {
      failedToSave(e);
    }
  }

  return {
    text,
    draft,
    lacking,
    paying,
    confirming,
    choices,
    choosing,
    picked,
    change,
    start,
    clear,
    write,
    pay,
    pick,
    step,
    closeChoices,
    confirm,
    record,
    skip,
  };
}
