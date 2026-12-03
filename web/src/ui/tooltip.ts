import type { Directive } from "vue";

// v-tip="text": a hint under an icon button on hover (after a short delay)
// and on keyboard focus. One element serves the whole page. The text also
// becomes the button's accessible name.

const DELAY = 400;
const GAP = 6;

let bubble: HTMLDivElement | null = null;
let owner: HTMLElement | null = null;
// The element whose hint is about to show.
let waiting: HTMLElement | null = null;
let timer: ReturnType<typeof setTimeout> | undefined;

function show(el: HTMLElement) {
  const text = el.dataset.tip;
  if (!text) return;
  bubble ??= Object.assign(document.createElement("div"), { className: "ui-tooltip" });
  bubble.setAttribute("role", "tooltip");
  bubble.textContent = text;
  document.body.append(bubble);
  owner = el;

  const anchor = el.getBoundingClientRect();
  const box = bubble.getBoundingClientRect();
  const below = anchor.bottom + GAP + box.height <= window.innerHeight;
  const top = below ? anchor.bottom + GAP : anchor.top - GAP - box.height;
  const left = anchor.left + anchor.width / 2 - box.width / 2;
  bubble.style.top = `${top}px`;
  bubble.style.left = `${Math.max(GAP, Math.min(left, window.innerWidth - box.width - GAP))}px`;
}

function hide() {
  clearTimeout(timer);
  bubble?.remove();
  owner = null;
  waiting = null;
}

const handlers = new WeakMap<HTMLElement, Record<string, EventListener>>();

function setText(el: HTMLElement, text: string | null | undefined) {
  if (text) {
    el.dataset.tip = text;
    el.setAttribute("aria-label", text);
  } else {
    delete el.dataset.tip;
  }
  if (owner !== el) return;
  if (text) show(el);
  else hide();
}

export const tip: Directive<HTMLElement, string | null | undefined> = {
  mounted(el, { value }) {
    setText(el, value);
    const on: Record<string, EventListener> = {
      // A hint inside another's (an amount in a row's cell) with no text of
      // its own leaves the outer one be.
      mouseenter: () => {
        if (!el.dataset.tip) return;
        clearTimeout(timer);
        waiting = el;
        timer = setTimeout(() => show(el), DELAY);
      },
      mouseleave: () => (owner === el || waiting === el) && hide(),
      focus: () => el.matches(":focus-visible") && show(el),
      blur: hide,
      // The click opens a menu or changes the row: the hint is in the way.
      pointerdown: hide,
    };
    for (const [event, handler] of Object.entries(on)) el.addEventListener(event, handler);
    handlers.set(el, on);
  },
  updated(el, { value, oldValue }) {
    if (value !== oldValue) setText(el, value);
  },
  unmounted(el) {
    for (const [event, handler] of Object.entries(handlers.get(el) ?? {}))
      el.removeEventListener(event, handler);
    if (owner === el) hide();
  },
};

declare module "vue" {
  interface GlobalDirectives {
    vTip: typeof tip;
  }
}
