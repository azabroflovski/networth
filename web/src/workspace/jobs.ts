import { computed, onMounted, onUnmounted, ref, watch } from "vue";
import { ApiError, api } from "@/lib/api/client";
import type { JobStatus } from "@/lib/api/types";
import { formatDay, localDate } from "@/lib/dates";
import { locale, t } from "@/lib/i18n";
import { failedToLoad, failedToSave } from "@/app/notice";
import { session } from "@/app/session";
import { ws } from "./path";

// What the app does by itself for the workspace (exchange rates, automatic
// payments), and asking for a run now: at most once every 10 minutes.
export async function jobStatuses() {
  return (await api<{ jobs: JobStatus[] }>("GET", `${ws()}/jobs`)).jobs;
}

export async function requestJob(kind: JobStatus["kind"]) {
  return (await api<{ job: JobStatus }>("POST", `${ws()}/jobs/${kind}/run`)).job;
}

// What the app does by itself for the workspace, as one job shows where it
// matters (rates under Currencies, automatic payments on their page): its
// status, asked again every few seconds while a run goes on, and asking
// for a run now, at most once every 10 minutes (the server says until when).
export function useJob(kind: JobStatus["kind"]) {
  const job = ref<JobStatus | null>(null);
  const now = ref(Date.now());

  let poll: ReturnType<typeof setTimeout> | undefined;
  async function load() {
    clearTimeout(poll);
    try {
      job.value = (await jobStatuses()).find((j) => j.kind === kind) ?? null;
    } catch (e) {
      failedToLoad(e);
    }
    now.value = Date.now();
    if (job.value?.running) poll = setTimeout(load, 2000);
  }
  const clock = setInterval(() => (now.value = Date.now()), 15_000);
  onMounted(load);
  onUnmounted(() => {
    clearTimeout(poll);
    clearInterval(clock);
  });
  watch(() => session.workspaceId, load);

  async function run() {
    try {
      job.value = await requestJob(kind);
    } catch (e) {
      if (!(e instanceof ApiError && e.status === 429)) failedToSave(e);
    }
    await load();
  }

  // Minutes until a run can be asked for again; 0 when it can.
  const wait = computed(() => {
    const at = job.value?.requestable_at;
    return at ? Math.max(0, Math.ceil((new Date(at).getTime() - now.value) / 60_000)) : 0;
  });

  return { job, wait, run, reload: load };
}

const time = (at: string) =>
  new Intl.DateTimeFormat(locale.value, { hour: "2-digit", minute: "2-digit" }).format(
    new Date(at),
  );

// "сегодня в 09:05", "17 ноября в 09:05".
export function when(at: string): string {
  const day = localDate(new Date(at));
  const date = day === localDate() ? t("jobs.today") : formatDay(day, locale.value);
  return t("jobs.at", { date, time: time(at) });
}

// "Попробуем снова в 09:21." after a failed run that will be retried.
export const retryText = (job: JobStatus) =>
  job.retry_at ? t("jobs.retry", { time: time(job.retry_at) }) : "";
