const pad = (n: number) => String(n).padStart(2, "0");

export function localDate(date = new Date()): string {
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
}

export function shiftDays(date: string, days: number): string {
  const [y = 0, m = 1, d = 1] = date.split("-").map(Number);
  return localDate(new Date(y, m - 1, d + days));
}

// Whole days from one date to another ("YYYY-MM-DD"), counted in UTC so a
// change of clocks does not cut a day short.
export function daysBetween(from: string, to: string): number {
  return Math.round((Date.parse(`${to}T00:00:00Z`) - Date.parse(`${from}T00:00:00Z`)) / 86_400_000);
}

export function shiftMonth(month: string, months: number): string {
  const [y = 0, m = 1] = month.split("-").map(Number);
  return localDate(new Date(y, m - 1 + months, 1)).slice(0, 7);
}

// "15 декабря"; with its year when it is not this one: "15 декабря 2017 г.".
export function formatDay(date: string, locale: string): string {
  const [y = 0, m = 1, d = 1] = date.split("-").map(Number);
  const year = y === new Date().getFullYear() ? {} : { year: "numeric" as const };
  return new Intl.DateTimeFormat(locale, { day: "numeric", month: "long", ...year }).format(
    new Date(y, m - 1, d),
  );
}

export function formatMonth(month: string, locale: string): string {
  const [y = 0, m = 1] = month.split("-").map(Number);
  const parts = new Intl.DateTimeFormat(locale, { month: "long", year: "numeric" }).formatToParts(
    new Date(y, m - 1, 1),
  );
  const text = parts
    .filter((p) => p.type === "month" || p.type === "year")
    .map((p) => p.value)
    .join(" ");
  return text.charAt(0).toUpperCase() + text.slice(1);
}

const firstOf = (month: string) => new Date(`${month}-01T00:00:00`);

// A month's name in a date, as it reads after a number or "since": "октября"
// ("October" in English).
function monthOf(month: string, locale: string, withYear = false): string {
  const parts = new Intl.DateTimeFormat(locale, {
    day: "numeric",
    month: "long",
    year: "numeric",
  }).formatToParts(firstOf(month));
  const part = (type: string) => parts.find((p) => p.type === type)?.value ?? "";
  return withYear ? `${part("month")} ${part("year")}` : part("month");
}

// A month ("YYYY-MM") as it reads after "since": "сентября 2026", "September 2026".
export const formatMonthSince = (month: string, locale: string) => monthOf(month, locale, true);

// "за те же дни октября": the month's name as in a date.
export const formatMonthOf = (month: string, locale: string) => monthOf(month, locale);

// "за октябрь": the month's name on its own.
export const formatMonthName = (month: string, locale: string) =>
  new Intl.DateTimeFormat(locale, { month: "long" }).format(firstOf(month));

// Under a chart: "нояб.", or "сент. 2026" where the year matters.
export function formatMonthShort(month: string, locale: string, withYear = false): string {
  const name = new Intl.DateTimeFormat(locale, { month: "short" }).format(firstOf(month));
  return withYear ? `${name} ${month.slice(0, 4)}` : name;
}

// "ноябрь 2026 г.": a month with its year, in full.
export const formatMonthYear = (month: string, locale: string) =>
  new Intl.DateTimeFormat(locale, { month: "long", year: "numeric" }).format(firstOf(month));

// "15 ноября 2026 г.": a day ("YYYY-MM-DD") with its year, in full.
export const formatDate = (date: string, locale: string) =>
  new Intl.DateTimeFormat(locale, { dateStyle: "long" }).format(new Date(`${date}T00:00:00`));

export function monthRange(month: string): { from: string; to: string } {
  return { from: `${month}-01`, to: shiftDays(`${shiftMonth(month, 1)}-01`, -1) };
}

// Every time zone the browser knows, as choices: its name and, beside it,
// the offset now ("UTC+5").
// Every zone, found by its full name; chosen, it reads as its city and offset
// ("Tashkent, UTC+5").
export function timeZoneOptions(): { value: string; label: string; hint: string; chip: string }[] {
  const now = new Date();
  return Intl.supportedValuesOf("timeZone").map((zone) => {
    const offset =
      new Intl.DateTimeFormat("en", { timeZone: zone, timeZoneName: "shortOffset" })
        .formatToParts(now)
        .find((p) => p.type === "timeZoneName")?.value ?? "";
    const utc = offset.replace("GMT", "UTC");
    const city = zone.split("/").at(-1)!.replace(/_/g, " ");
    return {
      value: zone,
      label: zone.replace(/_/g, " "),
      hint: utc,
      chip: zone === "UTC" ? zone : `${city}, ${utc}`,
    };
  });
}
