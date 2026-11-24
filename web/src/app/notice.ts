import { ref } from "vue";
import { ApiError } from "@/lib/api/client";
import { errorText, t } from "@/lib/i18n";

export const notice = ref<string | null>(null);
export const noticeKind = ref<"error" | "info">("error");
// An info notice may offer one action, such as undo.
export const noticeAction = ref<{ label: string; run: () => void } | null>(null);
let timer: ReturnType<typeof setTimeout> | undefined;

function show(text: string, kind: "error" | "info", action: typeof noticeAction.value = null) {
  notice.value = text;
  noticeKind.value = kind;
  noticeAction.value = action;
  clearTimeout(timer);
  timer = setTimeout(() => (notice.value = null), 6000);
}

export const showInfo = (text: string, action?: { label: string; run: () => void }) =>
  show(text, "info", action ?? null);

export function runNoticeAction() {
  const action = noticeAction.value;
  notice.value = null;
  action?.run();
}

export function showError(error: unknown, describe: (code: string) => string) {
  const code =
    error instanceof ApiError
      ? (Object.values(error.fields)[0]?.code ?? error.code)
      : "internal_error";
  show(describe(errorText(code)), "error");
}

// The two failures every page reports the same way.
export const failedToSave = (error: unknown) =>
  showError(error, (code) => t("error.save", { code }));
export const failedToLoad = (error: unknown) =>
  showError(error, (code) => t("error.load", { code }));
