// "Chrome · macOS" out of a user agent string: enough to recognise a device
// in the list of sessions. Order matters: Edge and Opera say "Chrome" too,
// Chrome says "Safari", iOS says "Mac OS X".
const browsers: [RegExp, string][] = [
  [/Edg\//, "Edge"],
  [/OPR\/|Opera/, "Opera"],
  [/YaBrowser/, "Yandex Browser"],
  [/Firefox\//, "Firefox"],
  [/Chrome\/|CriOS/, "Chrome"],
  [/Safari\//, "Safari"],
];
const systems: [RegExp, string][] = [
  [/iPhone|iPad|iPod/, "iOS"],
  [/Android/, "Android"],
  [/Mac OS X|Macintosh/, "macOS"],
  [/Windows/, "Windows"],
  [/Linux/, "Linux"],
];

const find = (list: [RegExp, string][], ua: string) => list.find(([re]) => re.test(ua))?.[1];

export function describeDevice(userAgent: string | null | undefined): string | null {
  if (!userAgent) return null;
  const parts = [find(browsers, userAgent), find(systems, userAgent)].filter(Boolean);
  return parts.length ? parts.join(" · ") : null;
}
