<script setup lang="ts">
import { type RouteLocationRaw, useRouter } from "vue-router";
import type { useLimitEditor } from "@/category/limit";
import { t } from "@/lib/i18n";
import { exponentOf } from "@/lib/money";
import { money } from "@/lib/money/show";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiContextMenu from "@/ui/UiContextMenu.vue";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import UiMoney from "@/ui/UiMoney.vue";
import type { Change, Row } from "./summary";

// One side of the period, categories as a list on a card: the name and how
// much after it (in the report's currency, said on top), the share on the
// right; under it one quiet line, the one
// thing worth saying: where the month's limit stands (over in red), else a
// change on the period before worth noticing, else nothing. A row goes to
// the category (money in none: to sorting it out); a right click (a long
// press) sets, changes or ends its limit, with `editor`, on a whole month,
// the field taking the quiet line.
const props = defineProps<{
  rows: Row[];
  currency: string;
  // Its amounts are estimates (by the rates): no zero fraction.
  whole?: boolean;
  link: (row: Row) => RouteLocationRaw;
  // Spending up is bad news, income up good.
  side: "expense" | "income";
  // Is there a period before to compare with.
  compared?: boolean;
  editor?: ReturnType<typeof useLimitEditor>;
  since?: string;
}>();

const router = useRouter();
const short = (value: string) => money(value, props.currency, { code: false });
const editingRow = (row: Row) => !!row.id && props.editor?.editing.value?.id === row.id;

// A change is said when it is worth noticing: twice as much, or a tenth.
function changeText(c: Change | null) {
  if (!props.compared || !c || c.kind === "same") return "";
  if (c.kind === "percent" && c.percent < 10) return "";
  const change = c.kind === "times" ? `×${c.times}` : `${c.up ? "+" : "−"}${c.percent}%`;
  return t("report.vs_previous", { change });
}
function changeTone(c: Change | null) {
  if (!c || c.kind === "same") return "";
  const up = c.kind === "times" || c.up;
  return up === (props.side === "expense") ? "bad" : "good";
}
function limitText(row: Row) {
  const l = row.limit;
  if (!l) return "";
  if (l.over) return t("report.limit_over_by", { amount: short(l.left) });
  if (l.ahead) return t("report.limit_ahead");
  return t("report.limit_left_of", { left: short(l.left), limit: short(l.amount) });
}

const edit = (row: Row) =>
  props.editor?.start({ id: row.id!, name: row.name, limit: row.limit?.amount });
function menu(row: Row) {
  const open = { label: t("report.open_category"), select: () => router.push(props.link(row)) };
  if (!row.id) return [{ label: t("report.sort_out"), select: open.select }];
  const id = row.id;
  const editor = props.editor;
  if (!editor) return [open];
  const limit = row.limit
    ? [
        { label: t("report.change_limit"), select: () => edit(row) },
        { label: t("category.end"), select: () => editor.end(id) },
      ]
    : [{ label: t("category.set_limit"), select: () => edit(row) }];
  return [...limit, open];
}
</script>

<template>
  <UiList>
    <UiContextMenu v-for="row in rows" :key="row.id ?? 'none'" :items="menu(row)">
      <UiListItem :to="editingRow(row) ? undefined : link(row)" :title="row.name">
        <template #inline>
          <UiMoney :value="row.total" :currency="currency" :whole="whole" :code="false" />
        </template>
        <template v-if="editingRow(row) || row.limit || changeText(row.change) || !row.id" #meta>
          <!-- The limit set in place, in the row being edited. -->
          <span v-if="editor && editingRow(row)" class="limit-field" @click.prevent>
            <UiAmountField
              v-model="editor.amount.value"
              class="limit-input"
              :currency="currency"
              :exponent="exponentOf(currency)"
              @keydown="editor.onKey"
              @blur="editor.save"
            />
            {{ t("report.limit_since", { month: since ?? "" }) }}
          </span>
          <span v-else-if="row.limit" :class="{ bad: row.limit.over }">{{ limitText(row) }}</span>
          <span v-else-if="!row.id">{{ t("report.sort_out_note") }} →</span>
          <span v-else :class="changeTone(row.change)">{{ changeText(row.change) }}</span>
        </template>
        <span class="share">{{ row.share ? `${row.share}%` : "<1%" }}</span>
      </UiListItem>
    </UiContextMenu>
  </UiList>
</template>

<style scoped>
.share {
  color: var(--muted);
  font-size: var(--text);
  font-variant-numeric: tabular-nums;
}
.bad {
  color: var(--danger);
}
.good {
  color: var(--income);
}
.limit-field {
  display: inline-flex;
  align-items: center;
  gap: var(--space-2);
  padding-block: var(--space-1);
  color: var(--muted);
}
.limit-input {
  width: 140px;
}
</style>
