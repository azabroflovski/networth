// A rate is said one of the dearer currency in the cheaper, so it is at
// least 1; it is a ratio, not money, so its decimals do not follow either
// currency. Like the central banks: always 4 below 10, else 2 ("1,0834",
// "3 270,29", "12 010,40").
export function formatRate(rate: string, locale: string): string {
  const decimals = Number(rate) < 10 ? 4 : 2;
  return new Intl.NumberFormat(locale, {
    minimumFractionDigits: decimals,
    maximumFractionDigits: decimals,
  }).format(Number(rate));
}
