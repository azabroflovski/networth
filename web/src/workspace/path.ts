import { session } from "@/app/session";

// Where the current workspace's resources are: `${ws()}/accounts`.
export const ws = () => {
  if (!session.workspaceId) throw new Error("no workspace selected");
  return `/workspaces/${session.workspaceId}`;
};
