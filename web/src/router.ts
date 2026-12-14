import { createRouter, createWebHistory, type RouteRecordRaw } from "vue-router";
import { whenUnauthorized } from "@/lib/api/client";
import { loadSession, session } from "@/app/session";

const routes: RouteRecordRaw[] = [
  {
    path: "/login",
    name: "login",
    component: () => import("./pages/Auth.vue"),
    meta: { public: true },
  },
  // Open to everyone, signed in or not.
  {
    path: "/terms",
    name: "terms",
    component: () => import("./pages/Terms.vue"),
    meta: { open: true },
  },
  {
    path: "/privacy",
    name: "privacy",
    component: () => import("./pages/Privacy.vue"),
    meta: { open: true },
  },
  // Signing up is signing in with a code: one page for both.
  { path: "/register", redirect: (to) => ({ name: "login", query: to.query }) },
  // The first workspace, or a new one (?new): made before anything else,
  // full screen, without the sidebar.
  {
    path: "/welcome",
    name: "welcome",
    component: () => import("./pages/Welcome.vue"),
    meta: { bare: true },
  },
  { path: "/", name: "home", component: () => import("./pages/Home.vue") },
  {
    path: "/transactions",
    name: "transactions",
    component: () => import("./pages/Transactions.vue"),
  },
  { path: "/accounts", name: "accounts", component: () => import("./pages/Accounts.vue") },
  { path: "/debts", name: "debts", component: () => import("./pages/Debts.vue") },
  { path: "/accounts/:id", name: "account", component: () => import("./pages/Account.vue") },
  {
    path: "/accounts/:id/balance",
    name: "account_balance",
    component: () => import("./pages/AccountBalance.vue"),
  },
  { path: "/report", name: "report", component: () => import("./pages/Report.vue") },
  { path: "/map", name: "map", component: () => import("./pages/Map.vue") },
  { path: "/recurring", name: "recurring", component: () => import("./pages/Recurring.vue") },
  { path: "/categories/:id", name: "category", component: () => import("./pages/Category.vue") },
  // Settings are a window over the current page (?settings=…); old
  // addresses open it.
  {
    path: "/settings/:section?",
    redirect: (to) => ({
      path: "/",
      query: { settings: (to.params.section as string) || "workspace" },
    }),
  },
  { path: "/people/:id", name: "person", component: () => import("./pages/Person.vue") },
  { path: "/profile", redirect: { path: "/", query: { settings: "profile" } } },
];

if (import.meta.env.DEV) {
  routes.push({ path: "/ui", name: "ui", component: () => import("./pages/UiKit.vue") });
}

// Last, so that it catches only what nothing else matched.
routes.push({
  path: "/:path(.*)*",
  name: "not_found",
  component: () => import("./pages/NotFound.vue"),
});

export const router = createRouter({ history: createWebHistory(), routes });

router.beforeEach(async (to) => {
  if (!session.ready) await loadSession();
  if (to.meta.open) return true;
  if (to.meta.public) return session.user ? { name: "home" } : true;
  if (!session.user)
    return { name: "login", query: to.fullPath === "/" ? {} : { next: to.fullPath } };
  // Nothing works without a workspace: until there is one, it is made first.
  const none = session.workspaces.length === 0;
  if (none && to.name !== "welcome") return { name: "welcome" };
  if (!none && to.name === "welcome" && !to.query.new) return { name: "home" };
  return true;
});

whenUnauthorized(() => {
  session.user = null;
  router.push({ name: "login" });
});
