import { ref, watch } from "vue";

// The colour theme of this browser: "system" follows the OS, "light" and
// "dark" are chosen in the appearance settings. It is set on <html> as
// data-theme (index.html does it before the first paint, so a dark page does
// not flash white); tokens.css picks the palette from it.
export const THEMES = ["system", "light", "dark"] as const;
export type Theme = (typeof THEMES)[number];

const key = "theme";

function saved(): Theme {
  try {
    const value = localStorage.getItem(key);
    return value === "light" || value === "dark" ? value : "system";
  } catch {
    return "system";
  }
}

export const theme = ref<Theme>(saved());

// Keeps <html> and the saved choice in step with `theme`; called once at start.
export function startTheme() {
  watch(
    theme,
    (value) => {
      if (value === "system") delete document.documentElement.dataset.theme;
      else document.documentElement.dataset.theme = value;
      try {
        if (value === "system") localStorage.removeItem(key);
        else localStorage.setItem(key, value);
      } catch {
        // Private mode: the choice lasts until reload.
      }
    },
    { immediate: true },
  );
}
