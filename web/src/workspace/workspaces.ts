import { api } from "@/lib/api/client";
import type { Invitation, Member, NewWorkspace, Workspace } from "@/lib/api/types";
import { loadSession, selectWorkspace, session } from "@/app/session";

const path = (id = session.workspaceId) => `/workspaces/${id}`;

function replace(workspace: Workspace) {
  session.workspaces = session.workspaces.map((w) => (w.id === workspace.id ? workspace : w));
}

// A workspace starts with categories in `language`, and with the accounts,
// debts and payments given, all made together; its time zone sets what
// "today" is.
export async function createWorkspace(input: NewWorkspace) {
  const { workspace } = await api<{ workspace: Workspace }>("POST", "/workspaces", input);
  session.workspaces.push(workspace);
  selectWorkspace(workspace.id);
  return workspace;
}

export async function updateWorkspace(changes: {
  name?: string;
  timezone?: string;
  base_currency?: string;
}) {
  const { workspace } = await api<{ workspace: Workspace }>("PATCH", path(), changes);
  replace(workspace);
}

export async function scheduleDeletion(confirm: string) {
  const { workspace } = await api<{ workspace: Workspace }>("DELETE", path(), { confirm });
  replace(workspace);
}

export async function cancelDeletion() {
  const { workspace } = await api<{ workspace: Workspace }>("POST", `${path()}/restore`);
  replace(workspace);
}

export const members = async () =>
  (await api<{ members: Member[] }>("GET", `${path()}/members`)).members;

export const setRole = (userId: string, role: Member["role"]) =>
  api("PATCH", `${path()}/members/${userId}`, { role });

export async function removeMember(userId: string) {
  await api("DELETE", `${path()}/members/${userId}`);
  if (userId === session.user?.id) await loadSession();
}

export const invitations = async () =>
  (await api<{ invitations: Invitation[] }>("GET", `${path()}/invitations`)).invitations;

export const invite = (email: string) => api("POST", `${path()}/invitations`, { email });

export const revokeInvitation = (id: string) => api("DELETE", `${path()}/invitations/${id}`);

export const myInvitations = async () =>
  (await api<{ invitations: Invitation[] }>("GET", "/invitations")).invitations;

export const declineInvitation = (id: string) => api("POST", `/invitations/${id}/decline`);

export async function acceptInvitation(id: string) {
  const { workspace } = await api<{ workspace: Workspace }>("POST", `/invitations/${id}/accept`);
  await loadSession();
  selectWorkspace(workspace.id);
}
