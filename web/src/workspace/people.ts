import { createAccount } from "./accounts";
import { refresh } from "./load";
import { ws } from "./path";
import { store } from "./store";
import { api } from "@/lib/api/client";
import type { Person } from "@/lib/api/types";

export async function createPerson(name: string): Promise<Person> {
  const { person } = await api<{ person: Person }>("POST", `${ws()}/people`, { name });
  store.people.push(person);
  return person;
}

export async function updatePerson(
  id: string,
  changes: { name?: string; description?: string | null },
) {
  const { person } = await api<{ person: Person }>("PATCH", `${ws()}/people/${id}`, changes);
  store.people = store.people.map((p) => (p.id === id ? person : p));
  await refresh();
}

// The person's account in that currency, opened if missing: plus when they
// owe me, minus when I owe them.
export function personAccount(personId: string, currency: string) {
  return createAccount({ type: "person", currency, person_id: personId });
}
