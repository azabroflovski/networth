import { ref, watchEffect } from "vue";
import { en } from "./locales/en";
import { ru } from "./locales/ru";

export type Messages = Record<keyof typeof ru, string>;
export type Locale = "ru" | "en";

const dictionaries: Record<Locale, Messages> = { ru, en };
const storageKey = "locale";

export const locale = ref<Locale>(initialLocale());

watchEffect(() => {
  document.documentElement.lang = locale.value;
  localStorage.setItem(storageKey, locale.value);
});

export function t(key: keyof Messages, params: Record<string, string | number> = {}): string {
  return dictionaries[locale.value][key].replace(/\{(\w+)\}/g, (match, name: string) =>
    name in params ? String(params[name]) : match,
  );
}

function initialLocale(): Locale {
  const saved = localStorage.getItem(storageKey);
  if (saved === "ru" || saved === "en") return saved;
  return navigator.language.startsWith("ru") ? "ru" : "en";
}
