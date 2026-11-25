import {
  PhArrowsClockwise,
  PhChartLine,
  PhHandshake,
  PhHouse,
  PhReceipt,
  PhWallet,
} from "@phosphor-icons/vue";

// The app's pages in the sidebar's order, with the letter that goes to each
// after G and the icon by its name. The sidebar and the ⌘K palette list them
// from here. `also`: pages under it, lighting it in the sidebar; `short`:
// the sidebar's name, where the full one does not fit; `section`: a section
// of the home page (its title leads there), in the palette, not the sidebar.
export const PAGES = [
  {
    name: "home",
    label: "nav.home",
    key: "H",
    icon: PhHouse,
    also: ["accounts", "debts", "account", "person"],
  },
  { name: "transactions", label: "nav.all_transactions", key: "O", icon: PhReceipt },
  { name: "accounts", label: "sidebar.accounts", key: "A", icon: PhWallet, section: true },
  { name: "debts", label: "sidebar.debts", key: "D", icon: PhHandshake, section: true },
  {
    name: "recurring",
    label: "nav.recurring",
    short: "nav.recurring_short",
    key: "P",
    icon: PhArrowsClockwise,
  },
  { name: "report", label: "nav.report", key: "R", icon: PhChartLine, also: ["category"] },
] as const;
