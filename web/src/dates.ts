const pad = (n: number) => String(n).padStart(2, "0");

export function localDate(date = new Date()): string {
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
}

export function shiftDays(date: string, days: number): string {
  const [y = 0, m = 1, d = 1] = date.split("-").map(Number);
  return localDate(new Date(y, m - 1, d + days));
}

export function shiftMonth(month: string, months: number): string {
  const [y = 0, m = 1] = month.split("-").map(Number);
  return localDate(new Date(y, m - 1 + months, 1)).slice(0, 7);
}

export function formatDay(date: string, locale: string): string {
  const [y = 0, m = 1, d = 1] = date.split("-").map(Number);
  return new Intl.DateTimeFormat(locale, { day: "numeric", month: "long" }).format(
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

export function monthRange(month: string): { from: string; to: string } {
  return { from: `${month}-01`, to: shiftDays(`${shiftMonth(month, 1)}-01`, -1) };
}
