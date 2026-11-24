import { computed, reactive } from "vue";
import { api, ApiError } from "@/lib/api/client";
import type { Identity, Provider, Session, User, Workspace } from "@/lib/api/types";
import { type Locale, locale } from "@/lib/i18n";
import type { MoneyFormat } from "@/lib/money";
import { moneyFormat } from "@/lib/money/show";
import { failedToSave } from "@/app/notice";

const storageKey = "workspace";

export const session = reactive({
  ready: false,
  user: null as User | null,
  workspaces: [] as Workspace[],
  workspaceId: null as string | null,
});

export const workspace = computed(
  () => session.workspaces.find((w) => w.id === session.workspaceId) ?? null,
);

export async function loadSession() {
  try {
    const me = await api<{ user: User; workspaces: Workspace[] }>("GET", "/me");
    session.user = me.user;
    locale.value = me.user.language;
    moneyFormat.value = me.user.settings.money_format;
    session.workspaces = me.workspaces;
    const saved = localStorage.getItem(storageKey);
    session.workspaceId = me.workspaces.some((w) => w.id === saved)
      ? saved
      : (me.workspaces[0]?.id ?? null);
  } catch (error) {
    if (!(error instanceof ApiError) || error.status !== 401) throw error;
    clear();
  } finally {
    session.ready = true;
  }
}

export function selectWorkspace(id: string) {
  session.workspaceId = id;
  localStorage.setItem(storageKey, id);
}

// Signing in, and up, by a code sent to the email; a new email gives its
// name too and becomes an account, without a workspace (made on the welcome
// screen, named, in a language and time zone the person has seen).
export const sendCode = (email: string, language: string) =>
  api("POST", "/auth/email/code", { email, language });

export async function signInWithCode(email: string, code: string, name?: string) {
  await api("POST", "/auth/email/verify", {
    email,
    code,
    name,
    language: locale.value,
    session: "cookie",
  });
  await loadSession();
}

// With a password set in the app.
export async function login(email: string, password: string) {
  await api("POST", "/auth/password", { email, password, session: "cookie" });
  await loadSession();
}

export async function logout() {
  await api("POST", "/auth/logout");
  clear();
}

function clear() {
  session.user = null;
  session.workspaces = [];
  session.workspaceId = null;
}

export async function updateProfile(changes: {
  name?: string;
  language?: Locale;
  settings?: Partial<User["settings"]>;
}) {
  const { user } = await api<{ user: User }>("PATCH", "/me", changes);
  session.user = user;
}

// The language shows at once; signed in, it is the account's, on every device,
// and goes back if the account did not take it.
export function setLanguage(language: Locale) {
  const before = locale.value;
  locale.value = language;
  if (session.user && session.user.language !== language)
    updateProfile({ language }).catch((e) => {
      locale.value = before;
      failedToSave(e);
    });
}

// Amounts change at once; the format is the account's, on every device, and
// goes back if the account did not take it.
export function setMoneyFormat(format: MoneyFormat) {
  const before = moneyFormat.value;
  moneyFormat.value = format;
  if (session.user && session.user.settings.money_format !== format)
    updateProfile({ settings: { money_format: format } }).catch((e) => {
      moneyFormat.value = before;
      failedToSave(e);
    });
}

// Providers (Google, …): signing in with one, or linking it from the
// profile, leaves the app for the provider and comes back.
export async function providers(): Promise<Provider[]> {
  return (await api<{ providers: Provider[] }>("GET", "/auth/providers")).providers;
}

export const providerSignInUrl = (key: string, returnTo?: string) =>
  `/api/auth/${key}?${new URLSearchParams({ language: locale.value, ...(returnTo && { return_to: returnTo }) })}`;

export const providerLinkUrl = (key: string, returnTo: string) =>
  `/api/me/identities/${key}/link?return_to=${encodeURIComponent(returnTo)}`;

export async function identities(): Promise<Identity[]> {
  return (await api<{ identities: Identity[] }>("GET", "/me/identities")).identities;
}

export const unlinkIdentity = (id: string) => api("DELETE", `/me/identities/${id}`);

// Signed-in devices of the user, this one first.
export async function listSessions(): Promise<Session[]> {
  const { sessions } = await api<{ sessions: Session[] }>("GET", "/me/sessions");
  return sessions;
}

export const endSession = (id: string) => api("DELETE", `/me/sessions/${id}`);
export const endOtherSessions = () => api("DELETE", "/me/sessions");

// A first password, or a change (with the current one).
export async function setPassword(password: string, current?: string) {
  await api("POST", "/me/password", { password, current_password: current });
  if (session.user) session.user.has_password = true;
}

// Signing in by a code stays (or a provider).
export async function removePassword() {
  await api("DELETE", "/me/password");
  if (session.user) session.user.has_password = false;
}
