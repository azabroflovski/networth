import type { Rate } from "@/lib/api/types";
import { formatDay } from "@/lib/dates";
import { t } from "@/lib/i18n";
import { formatRate } from "./format";

// Where a rate comes from, with its day: "Европейский центральный банк, 18 ноября", "свой, с 12 ноября".
export function rateSource(rate: Rate, locale: string): string {
  return t(`rates.source.${rate.source}`, { date: formatDay(rate.on, locale) });
}

// "1 USD = 12 010,40 UZS · Европейский центральный банк, 18 ноября".
export function rateLine(rate: Rate, locale: string): string {
  return `1 ${rate.unit} = ${formatRate(rate.rate, locale)} ${rate.quote} · ${rateSource(rate, locale)}`;
}
