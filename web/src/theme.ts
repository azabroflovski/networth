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

// How dense the interface is on this browser: text, rows, controls and air
// together (tokens.css, data-density on <html>); "normal" sets nothing.
export const DENSITIES = ["compact", "normal", "large"] as const;
export type Density = (typeof DENSITIES)[number];

const densityKey = "density";

function savedDensity(): Density {
  try {
    const value = localStorage.getItem(densityKey);
    return value === "compact" || value === "large" ? value : "normal";
  } catch {
    return "normal";
  }
}

export const density = ref<Density>(savedDensity());

// Keeps <html> and the saved choice in step with `density`; called once at start.
export function startDensity() {
  watch(
    density,
    (value) => {
      if (value === "normal") delete document.documentElement.dataset.density;
      else document.documentElement.dataset.density = value;
      try {
        if (value === "normal") localStorage.removeItem(densityKey);
        else localStorage.setItem(densityKey, value);
      } catch {
        // Private mode: the choice lasts until reload.
      }
    },
    { immediate: true },
  );
}
