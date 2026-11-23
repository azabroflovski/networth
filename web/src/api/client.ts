export type FieldError = { code: string; message: string } & Record<string, unknown>;

export class ApiError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    readonly fields: Record<string, FieldError> = {},
  ) {
    super(code);
  }
}

let onUnauthorized = () => {};
export function whenUnauthorized(handler: () => void) {
  onUnauthorized = handler;
}

export async function api<T>(method: string, path: string, body?: unknown): Promise<T> {
  const response = await fetch(`/api${path}`, {
    method,
    credentials: "same-origin",
    headers: body === undefined ? {} : { "content-type": "application/json" },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  if (response.status === 204) return undefined as T;
  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    // A failed sign-in or the session check is answered where it is made.
    if (response.status === 401 && path !== "/login" && path !== "/me") onUnauthorized();
    throw new ApiError(response.status, data.error ?? "internal_error", data.errors ?? {});
  }
  return data as T;
}

// A list goes as `key[]` once per item.
export const query = (params: Record<string, string | number | boolean | string[] | undefined>) => {
  const entries = Object.entries(params).flatMap(([k, v]): [string, string][] =>
    Array.isArray(v)
      ? v.map((item) => [`${k}[]`, item])
      : v === undefined || v === ""
        ? []
        : [[k, String(v)]],
  );
  return entries.length ? `?${new URLSearchParams(entries)}` : "";
};
