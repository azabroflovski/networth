import { ref, watchEffect } from "vue";
import { en } from "./locales/en";
import { examples, type ExampleKey } from "./locales/examples";
import { ru } from "./locales/ru";

export type Messages = Record<keyof typeof ru, string>;
export type Locale = "ru" | "en";

// Each language is named in itself, so it can be found from any other.
export const LANGUAGES: { value: Locale; label: string }[] = [
  { value: "ru", label: "Русский" },
  { value: "en", label: "English" },
];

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

export const has = (key: string): key is keyof Messages => key in ru;

// One example from the pool, at random and not the one shown last: taken
// once when a form opens, so it does not change while the form is in use.
const lastExample = new Map<ExampleKey, string>();
export function example(key: ExampleKey): string {
  const pool = examples[locale.value][key].filter((e) => e !== lastExample.get(key));
  const picked = pool[Math.floor(Math.random() * pool.length)]!;
  lastExample.set(key, picked);
  return picked;
}

export function errorText(code: string): string {
  const key = `errors.${code}`;
  return has(key) ? t(key) : t("errors.unknown", { code });
}

function initialLocale(): Locale {
  const saved = localStorage.getItem(storageKey);
  if (saved === "ru" || saved === "en") return saved;
  return navigator.language.startsWith("ru") ? "ru" : "en";
}
