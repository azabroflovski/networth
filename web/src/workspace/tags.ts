import { ws } from "./path";
import { store } from "./store";
import { api } from "@/lib/api/client";
import type { Tag } from "@/lib/api/types";

export async function createTag(name: string): Promise<Tag> {
  const { tag } = await api<{ tag: Tag }>("POST", `${ws()}/tags`, { name });
  store.tags.push(tag);
  return tag;
}

export async function renameTag(id: string, name: string) {
  const { tag } = await api<{ tag: Tag }>("PATCH", `${ws()}/tags/${id}`, { name });
  store.tags = store.tags.map((t) => (t.id === id ? tag : t));
}

export async function deleteTag(id: string) {
  await api("DELETE", `${ws()}/tags/${id}`);
  store.tags = store.tags.filter((t) => t.id !== id);
}
