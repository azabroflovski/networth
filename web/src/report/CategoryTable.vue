<script setup lang="ts">
import { computed } from "vue";
import type { RouteLocationRaw } from "vue-router";
import { RouterLink, useRouter } from "vue-router";
import { t } from "@/lib/i18n";
import { exponentOf } from "@/lib/money";
import { money } from "@/lib/money/show";
import type { useLimitEditor } from "@/category/limit";
import UiAmountField from "@/ui/UiAmountField.vue";
import UiMenu, { type MenuItem } from "@/ui/UiMenu.vue";
import UiMoney from "@/ui/UiMoney.vue";
import type { Change, Row } from "./summary";

// One side of the period, categories as a table across the page: how much,
// what share of the side, how it moved on the period before (when there is
// one to compare with; `than` says which, on hover) and the month's limit
// (when there are limits): what is left, over by how much, or spending
// faster than the month goes. Subcategories in a quiet line under their
// category; money in no category offers to sort it out. A column is there
// only when it has something to say. The name goes to the category (or to
// the operations in none); a row does nothing on a click, its ⋯ sets,
// changes or ends the limit (with `editor`, on a whole month) or opens the
// category; a click on a limit changes it in place. Narrow, a row folds into
// two lines.
const props = defineProps<{
  title: string;
  rows: Row[];
  currency: string;
  link: (row: Row) => RouteLocationRaw;
  than?: string;
  // Spending up is bad news, income up good.
  side: "expense" | "income";
  // The limit column even with no limit here, to line up with a table that
  // has one.
  limitColumn?: boolean;
  // Limits set here, on a whole month: the editor and the month they start.
  editor?: ReturnType<typeof useLimitEditor>;
  since?: string;
}>();

const router = useRouter();
const changes = computed(() => !!props.than);
const editing = computed(() => props.editor?.editing.value ?? null);
const limits = computed(
  () => props.limitColumn || props.rows.some((r) => r.limit) || !!editing.value,
);
const short = (value: string) => money(value, props.currency, { code: false });

function changeText(c: Change) {
  if (c.kind === "same") return "≈";
  if (c.kind === "times") return `▲ ×${c.times}`;
  return `${c.up ? "▲" : "▼"} ${c.percent}%`;
}
function menu(row: Row): MenuItem[] {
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
const edit = (row: Row) =>
  props.editor?.start({ id: row.id!, name: row.name, limit: row.limit?.amount });

function tone(c: Change) {
  if (c.kind === "same") return "";
  const up = c.kind === "times" || c.up;
  return up === (props.side === "expense") ? "bad" : "good";
}
</script>

<template>
  <div class="table" :class="{ changes, limits }">
    <div class="head">
      <span>{{ title }}</span>
      <span class="right">{{ t("report.col_amount") }}</span>
      <span class="right">{{ t("report.col_share") }}</span>
      <span v-if="changes" v-tip="than" class="right">{{ t("report.col_change") }}</span>
      <span v-if="limits">{{
        rows.some((r) => r.limit) || editor ? t("report.col_limit") : ""
      }}</span>
      <span />
    </div>
    <div v-for="row in rows" :key="row.id ?? 'none'" class="row">
      <span class="name">
        <RouterLink :to="link(row)">{{ row.name }}</RouterLink>
        <span v-if="row.subs.length" class="subs">
          {{ row.subs.map((sub) => `${sub.name} ${short(sub.total)}`).join(" · ") }}
        </span>
        <RouterLink v-else-if="!row.id" :to="link(row)" class="subs sort-out">
          {{ t("report.sort_out_note") }} →
        </RouterLink>
      </span>
      <UiMoney class="amount right" :value="row.total" :currency="currency" />
      <!-- A column each, wide; one quiet line, narrow. -->
      <span class="meta">
        <span class="share right"
          ><span class="narrow">{{ `${t("report.col_share_narrow")} ` }}</span
          >{{ row.share ? `${row.share}%` : "<1%" }}</span
        >
        <span v-if="changes" class="change right" :class="row.change ? tone(row.change) : ''">
          {{ row.change ? changeText(row.change) : t("report.new") }}
        </span>
        <span
          v-if="limits"
          class="limit"
          :class="{ over: row.limit?.over, ahead: row.limit?.ahead && !row.limit.over }"
        >
          <!-- The limit set in place: in the row being edited. -->
          <span v-if="editor && editing?.id === row.id" class="limit-field">
            <UiAmountField
              v-model="editor.amount.value"
              :currency="currency"
              :exponent="exponentOf(currency)"
              @keydown="editor.onKey"
              @blur="editor.save"
            />
            {{ t("report.limit_since", { month: since ?? "" }) }}
          </span>
          <template v-else-if="row.limit">
            <button
              v-if="editor"
              v-tip="t('report.change_limit')"
              type="button"
              class="editable"
              @click="edit(row)"
            >
              {{ short(row.limit.amount) }}
            </button>
            <template v-else>{{ short(row.limit.amount) }}</template>
            ·
            {{
              row.limit.over
                ? t("report.limit_over", { amount: short(row.limit.left) })
                : row.limit.ahead
                  ? t("report.limit_ahead")
                  : t("report.limit_left", { amount: short(row.limit.left) })
            }}
          </template>
        </span>
      </span>
      <UiMenu
        class="row-menu"
        :items="menu(row)"
        align="end"
        trigger="dots"
        :aria-label="t('report.actions')"
      />
    </div>
  </div>
</template>

<style scoped>
.table {
  --cols: minmax(0, 1fr) 140px 70px 28px;
  container-type: inline-size;
}
.table.changes {
  --cols: minmax(0, 1fr) 140px 70px 110px 28px;
}
.table.limits {
  --cols: minmax(0, 1fr) 140px 70px 280px 28px;
}
.table.changes.limits {
  --cols: minmax(0, 1fr) 140px 70px 110px 280px 28px;
}
.head,
.row {
  position: relative;
  display: grid;
  grid-template-columns: var(--cols);
  gap: 0 var(--space-4);
  align-items: baseline;
}
.head {
  padding-bottom: var(--space-2);
  color: var(--muted);
  font-size: var(--text-sm);
}
.row {
  padding-block: var(--space-2);
}
/* Only the column titles are underlined; rows go without lines, as the
   transactions do, and without a band under the pointer: they are read,
   not picked. */
.head::after {
  content: "";
  position: absolute;
  right: 0;
  bottom: 0;
  left: 0;
  height: 1px;
  background: var(--rule);
}
.right {
  text-align: right;
}
.meta {
  display: contents;
}
.narrow {
  display: none;
}
.name {
  min-width: 0;
}
.name a {
  color: var(--fg);
  text-decoration: none;
}
.name a:hover {
  text-decoration: underline;
}
.subs {
  display: block;
  overflow: hidden;
  color: var(--muted);
  font-size: var(--text-sm);
  text-overflow: ellipsis;
  white-space: nowrap;
}
.share,
.limit {
  color: var(--muted);
}
.change {
  color: var(--muted);
  white-space: nowrap;
}
.change.bad,
.limit.over,
.limit.ahead {
  color: var(--danger);
}
.sort-out {
  color: var(--accent);
  text-decoration: none;
}
.sort-out:hover {
  text-decoration: underline;
}
/* A limit changed in place: a soft frame on hover. */
.editable {
  padding: 0 var(--space-1);
  margin: 0 calc(-1 * var(--space-1));
  border: 1px solid transparent;
  border-radius: var(--radius);
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.editable:hover {
  border-color: var(--rule-strong);
}
.limit-field {
  display: inline-flex;
  align-items: center;
  gap: var(--space-2);
  color: var(--muted);
}
.limit-field :deep(input) {
  width: 130px;
}
/* The ⋯ is always there, faintly; clear on the row under the pointer. */
.row :deep(.row-menu) {
  opacity: 0.3;
}
.row:hover :deep(.row-menu),
.row :deep(.row-menu:focus-visible),
.row :deep(.row-menu[data-state="open"]) {
  opacity: 1;
}
.change.good {
  color: var(--income);
}
/* Narrow: the name and amount, the rest in a quiet line under them. */
@container (max-width: 640px) {
  .head {
    display: none;
  }
  .row {
    grid-template-columns: minmax(0, 1fr) auto 28px;
    grid-template-areas:
      "name amount menu"
      "meta meta menu";
  }
  .name {
    grid-area: name;
  }
  .amount {
    grid-area: amount;
  }
  .row :deep(.row-menu) {
    grid-area: menu;
    opacity: 1;
  }
  .meta {
    grid-area: meta;
    display: flex;
    flex-wrap: wrap;
    gap: 0 var(--space-3);
    font-size: var(--text-sm);
  }
  .meta > .right {
    text-align: left;
  }
  .narrow {
    display: inline;
  }
}
</style>
