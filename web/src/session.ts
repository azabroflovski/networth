import { computed, reactive } from "vue";
import { api, ApiError } from "@/api/client";
import type { Session, User, Workspace } from "@/api/types";
import { locale } from "@/i18n";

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

export async function login(email: string, password: string) {
  await api("POST", "/login", { email, password, session: "cookie" });
  await loadSession();
}

export async function register(name: string, email: string, password: string) {
  const timezone = Intl.DateTimeFormat().resolvedOptions().timeZone;
  // Default categories come in the language the person registers in.
  await api("POST", "/register", {
    name,
    email,
    password,
    timezone,
    language: locale.value,
    session: "cookie",
  });
  await loadSession();
}

export async function logout() {
  await api("POST", "/logout");
  clear();
}

function clear() {
  session.user = null;
  session.workspaces = [];
  session.workspaceId = null;
}

export async function updateProfile(name: string) {
  const { user } = await api<{ user: User }>("PATCH", "/me", { name });
  session.user = user;
}

// Signed-in devices of the user, this one first.
export async function listSessions(): Promise<Session[]> {
  const { sessions } = await api<{ sessions: Session[] }>("GET", "/me/sessions");
  return sessions;
}

export const endSession = (id: string) => api("DELETE", `/me/sessions/${id}`);
export const endOtherSessions = () => api("DELETE", "/me/sessions");

export async function changePassword(current: string, password: string) {
  await api("POST", "/me/password", { current_password: current, password });
}
