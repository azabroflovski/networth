// The sections of the settings window in its order: the person's own, then
// the workspace's. The window and the ⌘K palette list them from here.
export const ACCOUNT_SECTIONS = ["profile", "appearance", "sessions"] as const;
export const WORKSPACE_SECTIONS = [
  "workspace",
  "rates",
  "categories",
  "tags",
  "members",
  "activity",
] as const;
export const SECTIONS = [...ACCOUNT_SECTIONS, ...WORKSPACE_SECTIONS];
export type Section = (typeof SECTIONS)[number];

// What a section keeps in the address besides `settings` (where it is within
// itself: the rates' source looked at); left behind when another is opened.
export const SECTION_PARAMS: Partial<Record<Section, string[]>> = { rates: ["source"] };
