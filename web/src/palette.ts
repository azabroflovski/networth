import { reactive } from "vue";

// Whether the ⌘K palette is open; anything may open it.
export const palette = reactive({ open: false });

// How the palette is called, as this computer writes it.
export const paletteKeys = /Mac|iPhone|iPad/.test(navigator.platform) ? "⌘K" : "Ctrl K";
