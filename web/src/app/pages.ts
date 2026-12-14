import {
  PhArrowsClockwise,
  PhChartLine,
  PhGraph,
  PhHandshake,
  PhHouse,
  PhReceipt,
  PhWallet,
} from "@phosphor-icons/vue";

// The app's pages in the sidebar's order, with the letter that goes to each
// after G and the icon by its name. The sidebar and the ⌘K palette list them
// from here. `also`: pages under it, lighting it in the sidebar; `short`:
// the sidebar's name, where the full one does not fit.
export const PAGES = [
  {
    name: "home",
    label: "nav.home",
    key: "H",
    icon: PhHouse,
  },
  { name: "transactions", label: "nav.all_transactions", key: "O", icon: PhReceipt },
  { name: "accounts", label: "sidebar.accounts", key: "A", icon: PhWallet, also: ["account"] },
  { name: "debts", label: "sidebar.debts", key: "D", icon: PhHandshake, also: ["person"] },
  {
    name: "recurring",
    label: "nav.recurring",
    short: "nav.recurring_short",
    key: "P",
    icon: PhArrowsClockwise,
  },
  { name: "report", label: "nav.report", key: "R", icon: PhChartLine, also: ["category"] },
  { name: "map", label: "nav.map", key: "M", icon: PhGraph },
] as const;
