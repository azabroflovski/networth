<script setup lang="ts">
import { computed, nextTick, ref, watch } from "vue";
import { isOpenOwn } from "@/accounts/own";
import { useCommand } from "@/command/command";
import CommandResults from "@/command/CommandResults.vue";
import type { DuePayment } from "@/lib/api/types";
import { store } from "@/workspace/store";
import { example, t } from "@/lib/i18n";
import { payableNow } from "@/recurring/due";
import { dueTitle } from "@/recurring/targets";
import UiMoney from "@/ui/UiMoney.vue";
import Confirm from "./Confirm.vue";
import { leftText, offerItems, reasonText, signed } from "./describe";
import { type Changes, type Kind, KINDS, accountOf } from "./draft";
import { againFor, dueFor } from "./offers";
import AccountPart from "./parts/AccountPart.vue";
import CategoryPart from "./parts/CategoryPart.vue";
import DatePart from "./parts/DatePart.vue";
import DirectionPart from "./parts/DirectionPart.vue";
import KindPart from "./parts/KindPart.vue";
import PersonPart from "./parts/PersonPart.vue";
import { known } from "./sources";
import { groupAmount, regroup } from "./text";
import { useComposer } from "./useComposer";

// The box to write or find anything, shown: the text, the draft's parts
// under it, and over the page the list that fits the moment (accounts to
// pick, the confirmation, or what the text finds). The state and what it
// does are useComposer's; here the keys are routed and the focus kept in
// the text. Nothing under the box moves.
const props = defineProps<{ placeholder: string; recent: string[] }>();

const c = useComposer();
const { text, draft, lacking, paying, confirming, choices, choosing, picked } = c;
const field = ref<HTMLTextAreaElement>();
const focus = () => field.value?.focus();

// Recent records are offered on ↓ in the empty field, not on a click.
const asked = ref(false);
const again = (q: string) => againFor(q, props.recent, asked.value);
const offers = (q: string) =>
  offerItems(
    dueFor(q, payableNow(), dueTitle),
    again(q).map((r) => groupAmount(r, known())),
    { pay: payDue, write: c.write },
  );
const search = useCommand(c.clear, { query: text, offers, record: (kind) => begin(kind) });
const { active, shown, rows, nothing } = search;

// With a kind picked and nothing written yet, the field shows how to write
// it ("кофе 30 000").
// A new example each time a kind is picked.
const kindExample = ref("");
watch(
  () => draft.value?.kind,
  (kind) => kind && (kindExample.value = example(`write_${kind}`)),
  { immediate: true },
);
const hint = computed(() =>
  draft.value && !text.value
    ? t(`composer.example.${draft.value.kind}`, { example: kindExample.value })
    : props.placeholder,
);

// Words without an amount are a search; unless there is a record to write
// again, the list ends by saying an amount would make them a record.
const tip = computed(() => {
  const typed = text.value.trim();
  if (!typed || draft.value || /\d/.test(typed) || again(typed).length) return "";
  return t("composer.amount_tip");
});

const account = computed(
  () => draft.value && store.accounts.find((a) => a.id === accountOf(draft.value!)),
);
const amount = computed(() => draft.value && signed(draft.value));
const note = computed(() => {
  const d = draft.value;
  if (!d) return "";
  if (lacking.value.includes("amount")) return t("composer.need_amount");
  if (lacking.value.includes("same_currency")) return t("composer.other_currency");
  const why = paying.value
    ? t("composer.scheduled")
    : d.kind === "expense" || d.kind === "income"
      ? reasonText(d.reason)
      : "";
  return [why, leftText(d)].filter(Boolean).join(" · ");
});

const choiceRows = computed(() =>
  choices.value.map((choice, i) => {
    const d = draft.value!;
    const owned = store.accounts.find((a) => a.id === choice.accountId);
    const sum = signed(d);
    const why = [reasonText(choice.reason), leftText(d, choice.accountId)].filter(Boolean);
    const item = {
      group: t("entry.account"),
      label: owned?.name ?? "",
      hint: why.join(" · ") || undefined,
      money: sum && owned ? { amount: sum, currency: owned.currency } : undefined,
      stay: true,
      run: () => {
        c.pick(choice.accountId, false);
        focus();
      },
    };
    return { item, i, heading: i === 0 ? item.group : null };
  }),
);

// The amount is grouped as it is typed ("30 000"). The change goes through
// the browser's editing, so ⌘Z still steps back: a step back is left as it
// is (regrouping it would cut the browser's history), and so is a word
// being composed (IME).
function onInput(event: Event) {
  const box = field.value;
  const how = (event as InputEvent).inputType ?? "";
  if (!box || (event as InputEvent).isComposing || how.startsWith("history")) return;
  const edit = regroup(box.value, box.selectionStart, known());
  if (!edit) return;
  box.setSelectionRange(edit.from, edit.to);
  if (!document.execCommand("insertText", false, edit.insert)) {
    box.setRangeText(edit.insert, edit.from, edit.to);
    text.value = box.value;
  }
  box.setSelectionRange(edit.caret, edit.caret);
}

// The box grows with the text, up to its max height.
watch(text, async () => {
  await nextTick();
  const box = field.value;
  if (!box) return;
  box.style.height = "auto";
  box.style.height = `${box.scrollHeight}px`;
});

// Enter shows what will be recorded, Enter again records it; ⌘Enter
// records at once. Arrows pick the account under a draft. Esc steps back:
// from the confirmation or the accounts to the draft, from the draft to an
// empty field. Tab takes the first record to write again.
function onKey(event: KeyboardEvent) {
  if (event.isComposing) return;
  const key = event.key;
  const typed = text.value.trim();
  if (key === "Escape" && confirming.value) confirming.value = false;
  else if (key === "Escape" && choosing.value) c.closeChoices();
  else if (key === "Escape" && (text.value || draft.value)) c.clear();
  else if ((key === "ArrowDown" || key === "ArrowUp") && draft.value) {
    if (!confirming.value) c.step(key === "ArrowDown" ? 1 : -1);
  } else if (key === "Enter" && draft.value) {
    if (confirming.value || event.metaKey || event.ctrlKey) record();
    else c.confirm();
  } else if (key === "ArrowDown" && !text.value && !asked.value) asked.value = true;
  else if (key === "Tab" && !event.shiftKey && !draft.value && again(typed).length)
    c.write(again(typed)[0]!);
  else return search.onKey(event);
  event.preventDefault();
}

// Leaving the field closes the list it was asked for.
function onFocusOut(event: FocusEvent) {
  const to = event.relatedTarget as Node | null;
  if (!to || !(event.currentTarget as Node).contains(to)) asked.value = false;
}

// Whatever was clicked, the keyboard goes back to the text.
function changed(what: Changes) {
  c.change(what);
  focus();
}
function begin(kind: Kind) {
  c.start(kind);
  focus();
}
function record() {
  focus();
  c.record();
}
function backToDraft() {
  confirming.value = false;
  focus();
}
// A payment due starts as a draft, the caret after its text.
function payDue(due: DuePayment) {
  c.pay(due);
  focus();
  nextTick(() => field.value?.setSelectionRange(text.value.length, text.value.length));
}

defineExpose({ focus });
</script>

<template>
  <div class="composer" @keydown="onKey" @focusout="onFocusOut">
    <div class="composer-box">
      <textarea
        ref="field"
        v-model="text"
        rows="1"
        @input="onInput"
        class="composer-field"
        :placeholder="hint"
        :aria-label="hint"
        role="combobox"
        :aria-expanded="!draft && shown.length > 0"
        aria-controls="palette-list"
        :aria-activedescendant="!draft && shown.length ? `palette-option-${active}` : undefined"
        autocomplete="off"
        spellcheck="false"
      />
      <div v-if="draft" class="composer-bar">
        <KindPart :kind="draft.kind" :disabled="!!paying" @change="changed({ kind: $event })" />
        <template v-if="draft.kind === 'transfer'">
          <AccountPart
            :disabled="!!paying"
            :account-id="draft.fromId"
            :missing="lacking.includes('from')"
            :placeholder="t('transaction.fact.from')"
            @change="changed({ fromId: $event })"
          />
          <span class="composer-arrow">→</span>
          <AccountPart
            :disabled="!!paying"
            :account-id="draft.toId"
            :missing="lacking.includes('to') || lacking.includes('same_currency')"
            :placeholder="t('transaction.fact.to')"
            @change="changed({ toId: $event })"
          />
        </template>
        <template v-else-if="draft.kind === 'debt'">
          <DirectionPart
            :direction="draft.direction"
            :person-id="draft.personId"
            :account-id="draft.accountId"
            @change="changed({ direction: $event })"
          />
          <PersonPart
            :person-id="draft.personId"
            :missing="lacking.includes('person')"
            @change="changed({ personId: $event })"
          />
          <AccountPart
            :account-id="draft.accountId"
            :missing="lacking.includes('account')"
            @change="changed({ accountId: $event })"
          />
        </template>
        <template v-else>
          <AccountPart
            :disabled="!!paying"
            :account-id="draft.accountId"
            :missing="lacking.includes('account')"
            @change="changed({ accountId: $event })"
          />
          <CategoryPart
            :disabled="!!paying"
            :kind="draft.kind"
            :category-id="draft.categoryId"
            @change="changed({ categoryId: $event })"
          />
        </template>
        <DatePart :date="draft.date" @change="changed({ date: $event })" />
        <span class="composer-note">{{ note }}</span>
        <UiMoney
          format="full"
          v-if="account && amount"
          class="composer-money"
          :value="amount"
          :currency="account.currency"
          sign="always"
        />
      </div>
      <div v-else class="composer-bar">
        <button
          v-for="kind in KINDS"
          :key="kind"
          type="button"
          class="part"
          :disabled="!store.accounts.some(isOpenOwn)"
          @click="begin(kind)"
        >
          {{ t(`type.${kind}`) }}
        </button>
      </div>
    </div>
    <Confirm
      v-if="draft && confirming"
      class="composer-confirm"
      :draft="draft"
      :skippable="!!paying"
      @record="record"
      @edit="backToDraft"
      @skip="c.skip"
    />
    <CommandResults
      v-if="choosing"
      class="composer-results"
      :rows="choiceRows"
      :active="picked"
      :nothing="false"
      @run="(item) => item.run()"
    />
    <CommandResults
      v-if="!draft && (shown.length || nothing || tip)"
      class="composer-results"
      :rows="rows"
      :active="active"
      :nothing="nothing"
      :tip="tip"
      @run="search.run"
      @hover="active = $event"
    />
  </div>
</template>

<style scoped>
.composer {
  position: relative;
}
.composer-box {
  border: 1px solid var(--rule-strong);
  border-radius: var(--radius-lg);
  background: var(--raised);
}
.composer-box:focus-within {
  border-color: var(--muted);
}
.composer-field {
  display: block;
  width: 100%;
  min-height: 64px;
  max-height: 160px;
  padding: var(--space-4) var(--space-4) var(--space-2);
  border: 0;
  background: none;
  color: inherit;
  font: inherit;
  font-size: var(--text-lg);
  line-height: 1.5;
  resize: none;
  outline: none;
}
/* The box around it shows the focus. */
.composer-field:focus-visible {
  outline: none;
}
.composer-bar {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-1);
  padding: 0 var(--space-2) var(--space-2);
  font-size: var(--text-sm);
}
/* Every part is a chip: a control to click. */
/* Parts are soft tinted chips, no frame: the box already has the one
   border. A locked part is plain text; a missing one, tinted red. */
.composer-bar :deep(.part) {
  flex: none;
  max-width: 45%;
  white-space: nowrap;
  padding: 3px var(--space-2);
  border: 1px solid transparent;
  border-radius: var(--radius);
  background: var(--hover);
  color: var(--fg);
  font: inherit;
}
/* The day's chip sits in the day menu's own box, so 45% would be of that:
   a date is short anyway. */
.composer-bar :deep(.ui-day-menu .part) {
  max-width: none;
}
.composer-bar :deep(.part:hover:not(:disabled)) {
  background: var(--hover-strong);
}
.composer-bar .part.quiet {
  background: none;
  color: var(--muted);
}
.composer-bar :deep(.part.fixed) {
  background: none;
  color: var(--muted);
  cursor: default;
}
.composer-bar :deep(.part.fixed:hover) {
  background: none;
}
.composer-bar :deep(.part.missing) {
  background: color-mix(in oklch, var(--danger) 10%, transparent);
  color: var(--danger);
}
/* A choice inside a chip is the chip's text: no frame or width of its own;
   its chevron as small as the kind's and the day's. */
.composer-bar :deep(.part .ui-inline-choice) {
  gap: var(--space-1);
  min-width: 0;
  margin: 0;
  padding: 0;
  border: 0;
}
.composer-arrow {
  color: var(--muted);
}
.composer-note {
  flex: 1;
  min-width: 0;
  padding-left: var(--space-1);
  overflow: hidden;
  color: var(--muted);
  text-overflow: ellipsis;
  white-space: nowrap;
}
.composer-money {
  flex: none;
  margin-left: auto;
  padding-right: var(--space-2);
}
/* They open over the page: nothing under the box moves. The confirmation
   stays while it waits, the list only while the box has the focus. */
.composer-results,
.composer-confirm {
  position: absolute;
  top: calc(100% + var(--space-1));
  right: 0;
  left: 0;
  z-index: 10;
  max-height: 50vh;
  border: var(--surface-border);
  border-radius: var(--surface-radius);
  background: var(--raised);
  box-shadow: var(--surface-shadow);
}
.composer:not(:focus-within) .composer-results,
.composer:has(.ui-day-anchor[data-state="open"]) .composer-results {
  display: none;
}
</style>
