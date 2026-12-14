// A text of several sentences, the empty ones left out: one alone has no full
// stop at its end (a rule of the interface's texts), two or more are
// written out with theirs.
export function sentences(...parts: string[]): string {
  const said = parts.filter(Boolean);
  return said.length > 1
    ? said.map((p) => (p.endsWith(".") ? p : `${p}.`)).join(" ")
    : (said[0] ?? "");
}
