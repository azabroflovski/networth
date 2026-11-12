import { createRouter, createWebHistory, type RouteRecordRaw } from "vue-router";

const routes: RouteRecordRaw[] = [
  { path: "/", name: "operations", component: () => import("./pages/Operations.vue") },
  { path: "/accounts/:id", name: "account", component: () => import("./pages/Account.vue") },
  { path: "/report", name: "report", component: () => import("./pages/Report.vue") },
  { path: "/settings", name: "settings", component: () => import("./pages/Settings.vue") },
];

if (import.meta.env.DEV) {
  routes.push({ path: "/ui", name: "ui", component: () => import("./pages/UiKit.vue") });
}

export const router = createRouter({ history: createWebHistory(), routes });
