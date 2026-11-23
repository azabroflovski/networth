import { ws } from "./path";
import { api } from "@/lib/api/client";
import type { RateSource, Rates, SourceRates, Total } from "@/lib/api/types";

// The base currency and the rates of the workspace's other currencies
// against it; its own rate of a pair, as typed (one `currency` is worth
// `rate` of `quote`), set from today or dropped from today.
export async function currencyRates() {
  return (await api<{ rates: Rates }>("GET", `${ws()}/rates`)).rates;
}

export async function setRate(currency: string, quote: string, rate: string) {
  return (await api<{ rates: Rates }>("PUT", `${ws()}/rates/${currency}/${quote}`, { rate })).rates;
}

export async function clearRate(currency: string, quote: string) {
  return (await api<{ rates: Rates }>("DELETE", `${ws()}/rates/${currency}/${quote}`)).rates;
}

// The sources' rates as each gives them, the same for everyone: to look at.
export async function rateSources() {
  return (await api<{ sources: RateSource[] }>("GET", "/rates/sources")).sources;
}

export async function sourceRates(name: string) {
  return (await api<{ source: SourceRates }>("GET", `/rates/sources/${name}`)).source;
}

// Amounts added up here (an operations day), each group estimated in the
// base currency by the rates of its day, in the order given.
export async function estimates(
  groups: { on: string; amounts: { currency: string; amount: string }[] }[],
) {
  if (!groups.length) return [];
  return (await api<{ estimates: Total[] }>("POST", `${ws()}/rates/estimates`, { groups }))
    .estimates;
}
