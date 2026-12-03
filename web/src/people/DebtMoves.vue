<script setup lang="ts">
import { PhArrowDownLeft, PhArrowUpRight } from "@phosphor-icons/vue";
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from "reka-ui";
import { computed, ref } from "vue";
import type { Account } from "@/lib/api/types";
import { t } from "@/lib/i18n";
import UiList from "@/ui/UiList.vue";
import UiListItem from "@/ui/UiListItem.vue";
import DebtCard from "./DebtCard.vue";
import { plain, stateOf } from "./debt";

// `open`: the person's accounts with something owed.
const props = defineProps<{ personId: string; open: Account[] }>();

// The moves fit the debt, as the rows of a card: what is owed is settled
// first (the whole sum, to edit for a part), then more of the same; with
// nothing owed, either way. One card at a time opens under its row.
type Move = {
  key: string;
  label: string;
  direction: "to" | "from";
  amount?: string;
  currency?: string;
};
const moves = computed<Move[]>(() => {
  const open = props.open;
  const several = open.length > 1;
  const settling = open.map((a): Move => {
    const owesMe = stateOf(a.balance) === "owes_me";
    const label = t(owesMe ? "person.move.get_back" : "person.move.repay");
    return {
      key: `settle-${a.id}`,
      label: several ? `${label} · ${a.currency}` : label,
      direction: owesMe ? "from" : "to",
      amount: plain(a.balance),
      currency: a.currency,
    };
  });
  if (open.length === 1) {
    const owesMe = stateOf(open[0]!.balance) === "owes_me";
    return [
      ...settling,
      {
        key: "more",
        label: t(owesMe ? "person.move.lend_more" : "person.move.borrow_more"),
        direction: owesMe ? "to" : "from",
        currency: open[0]!.currency,
      },
    ];
  }
  return [
    ...settling,
    { key: "lend", label: t("person.move.lend"), direction: "to" },
    { key: "borrow", label: t("person.move.borrow"), direction: "from" },
  ];
});
const moving = ref<string | null>(null);
</script>

<template>
  <UiList>
    <PopoverRoot
      v-for="m in moves"
      :key="m.key"
      :open="moving === m.key"
      @update:open="(now: boolean) => (moving = now ? m.key : null)"
    >
      <PopoverTrigger as-child>
        <UiListItem
          button
          :icon="m.direction === 'to' ? PhArrowUpRight : PhArrowDownLeft"
          :title="m.label"
        />
      </PopoverTrigger>
      <PopoverPortal>
        <PopoverContent class="debt-pop" side="bottom" align="start" :side-offset="6">
          <DebtCard
            :person-id="personId"
            :direction="m.direction"
            :amount="m.amount"
            :currency="m.currency"
            @done="moving = null"
          />
        </PopoverContent>
      </PopoverPortal>
    </PopoverRoot>
  </UiList>
</template>
