import { ws } from "./path";
import { api, query } from "@/lib/api/client";
import type { ActivityEvent } from "@/lib/api/types";

// The workspace's log, newest first; with `subjectId`, what happened to one
// thing (an operation's history).
export async function activityLog(cursor?: string, subjectId?: string) {
  return api<{ events: ActivityEvent[]; next_cursor: string | null }>(
    "GET",
    `${ws()}/activity${query({ limit: 50, cursor, subject_id: subjectId })}`,
  );
}
