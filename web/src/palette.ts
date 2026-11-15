import { reactive } from "vue";
import { session } from "./session";

// Whether the ⌘K palette is open; anything may open it.
export const palette = reactive({ open: false });

// How the palette is called, as this computer writes it.
export const paletteKeys = /Mac|iPhone|iPad/.test(navigator.platform) ? "⌘K" : "Ctrl K";

// What was opened lately and how often, by key ("account:<id>",
// "page:report", "write:expense"), kept in this browser per workspace: the
// palette starts with it and ranks by it.
type Use = { count: number; last: number };
const KEEP = 50;
const DAY = 86_400_000;
const storageKey = () => `palette-uses:${session.workspaceId}`;
export const uses = reactive<Record<string, Use>>({});

export function loadUses() {
  for (const key of Object.keys(uses)) delete uses[key];
  try {
    Object.assign(uses, JSON.parse(localStorage.getItem(storageKey()) ?? "{}"));
  } catch {
    // A private window or a broken entry: no memory, nothing else changes.
  }
}

export function noteUse(key: string) {
  uses[key] = { count: (uses[key]?.count ?? 0) + 1, last: Date.now() };
  const kept = Object.entries(uses)
    .toSorted(([, a], [, b]) => b.last - a.last)
    .slice(0, KEEP);
  try {
    localStorage.setItem(storageKey(), JSON.stringify(Object.fromEntries(kept)));
  } catch {
    // As above.
  }
}

// Often and lately: each use counts less as days pass.
export function useScore(key: string): number {
  const use = uses[key];
  return use ? use.count / (1 + (Date.now() - use.last) / DAY) : 0;
}
