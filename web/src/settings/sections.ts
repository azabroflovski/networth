// The sections of the settings window in its order: the person's own, then
// the workspace's. The window and the ⌘K palette list them from here.
export const ACCOUNT_SECTIONS = ["profile", "appearance", "sessions"] as const;
export const WORKSPACE_SECTIONS = [
  "workspace",
  "categories",
  "tags",
  "members",
  "activity",
] as const;
export const SECTIONS = [...ACCOUNT_SECTIONS, ...WORKSPACE_SECTIONS];
export type Section = (typeof SECTIONS)[number];
