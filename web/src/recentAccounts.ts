import { ref } from "vue";

// Accounts this browser recently posted from, newest first: the account
// choice lists them on top. A convenience only; losing it changes nothing.

const KEY = "recentAccounts";
const MAX = 10;

function load(): string[] {
  try {
    const value: unknown = JSON.parse(localStorage.getItem(KEY) ?? "[]");
    return Array.isArray(value) ? value.filter((id) => typeof id === "string") : [];
  } catch {
    return [];
  }
}

export const recentAccounts = ref<string[]>(load());

export function rememberAccounts(ids: string[]) {
  recentAccounts.value = [...ids, ...recentAccounts.value.filter((id) => !ids.includes(id))].slice(
    0,
    MAX,
  );
  try {
    localStorage.setItem(KEY, JSON.stringify(recentAccounts.value));
  } catch {
    // Private mode: the order lasts until reload.
  }
}
