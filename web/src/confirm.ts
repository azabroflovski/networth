import { reactive } from "vue";

// A confirmation in the app's own dialog instead of window.confirm:
// `if (await ask({...})) ...`. One dialog serves the whole app (ConfirmDialog
// in App.vue); asking again while it is open declines the earlier question.

export type Question = {
  title: string;
  text?: string;
  confirm: string;
  cancel?: string;
  danger?: boolean;
};

export const question = reactive({
  current: null as Question | null,
  resolve: null as ((answer: boolean) => void) | null,
});

export function ask(q: Question): Promise<boolean> {
  question.resolve?.(false);
  return new Promise((resolve) => {
    question.current = q;
    question.resolve = resolve;
  });
}

export function answer(value: boolean) {
  question.resolve?.(value);
  question.current = null;
  question.resolve = null;
}
