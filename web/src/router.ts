import { createRouter, createWebHistory, type RouteRecordRaw } from "vue-router";

const routes: RouteRecordRaw[] = [{ path: "/", component: () => import("./pages/Home.vue") }];

if (import.meta.env.DEV) routes.push({ path: "/ui", component: () => import("./pages/UiKit.vue") });

export const router = createRouter({ history: createWebHistory(), routes });
