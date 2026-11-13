import { createRouter, createWebHistory, type RouteRecordRaw } from "vue-router";
import { whenUnauthorized } from "@/api/client";
import { loadSession, session } from "@/session";

const routes: RouteRecordRaw[] = [
  {
    path: "/login",
    name: "login",
    component: () => import("./pages/Auth.vue"),
    meta: { public: true },
  },
  {
    path: "/register",
    name: "register",
    component: () => import("./pages/Auth.vue"),
    meta: { public: true },
  },
  { path: "/", name: "operations", component: () => import("./pages/Operations.vue") },
  { path: "/accounts/:id", name: "account", component: () => import("./pages/Account.vue") },
  { path: "/recurring", name: "recurring", component: () => import("./pages/Recurring.vue") },
  { path: "/report", name: "report", component: () => import("./pages/Report.vue") },
  // Settings are a window over the current page (?settings=…); old
  // addresses open it.
  {
    path: "/settings/:section?",
    redirect: (to) => ({
      path: "/",
      query: { settings: (to.params.section as string) || "workspace" },
    }),
  },
  { path: "/activity", name: "activity", component: () => import("./pages/Activity.vue") },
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
  if (to.meta.public) return session.user ? { name: "operations" } : true;
  if (!session.user)
    return { name: "login", query: to.fullPath === "/" ? {} : { next: to.fullPath } };
  return true;
});

whenUnauthorized(() => {
  session.user = null;
  router.push({ name: "login" });
});
