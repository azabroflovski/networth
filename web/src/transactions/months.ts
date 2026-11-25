import { localDate } from "@/lib/dates";
import { locale } from "@/lib/i18n";

// A month as the feed names it: "Ноябрь", with the year when it is not this
// one: "Октябрь 2025".
export function monthName(month: string) {
  const [y = 0, m = 1] = month.split("-").map(Number);
  const options: Intl.DateTimeFormatOptions =
    month.slice(0, 4) === localDate().slice(0, 4)
      ? { month: "long" }
      : { month: "long", year: "numeric" };
  const text = new Intl.DateTimeFormat(locale.value, options).format(new Date(y, m - 1, 1));
  return text.charAt(0).toUpperCase() + text.slice(1);
}
