// The app's pages in the sidebar's order, with the letter that goes to each
// after G. The sidebar and the ⌘K palette list them from here.
export const PAGES = [
  { name: "home", label: "nav.home", key: "H" },
  { name: "transactions", label: "nav.all_transactions", key: "O" },
  { name: "report", label: "nav.report", key: "R" },
  { name: "recurring", label: "nav.recurring", key: "P" },
] as const;
