import { ws } from "./path";
import { store } from "./store";
import { api } from "@/lib/api/client";
import type { Category } from "@/lib/api/types";

export async function createCategory(
  name: string,
  kind: Category["kind"],
  parentId: string | null = null,
): Promise<Category> {
  const { category } = await api<{ category: Category }>("POST", `${ws()}/categories`, {
    name,
    kind,
    ...(parentId ? { parent_id: parentId } : {}),
  });
  store.categories.push(category);
  return category;
}

export async function updateCategory(id: string, changes: { name?: string; archived?: boolean }) {
  const { category } = await api<{ category: Category }>(
    "PATCH",
    `${ws()}/categories/${id}`,
    changes,
  );
  store.categories = store.categories.map((c) => (c.id === id ? category : c));
}

export async function setBudget(
  categoryId: string,
  currency: string,
  amount: string,
  month: string,
) {
  await api("PUT", `${ws()}/budgets`, { category_id: categoryId, currency, amount, month });
}
