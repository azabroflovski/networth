import { formatDay, localDate, shiftDays } from "@/lib/dates";
import { locale, t } from "./index";

// A day as said near today: "сегодня", "вчера", else "16 ноября".
export function dayText(date: string) {
  if (date === localDate()) return t("date.today_short");
  if (date === shiftDays(localDate(), -1)) return t("date.yesterday_short");
  return formatDay(date, locale.value);
}
