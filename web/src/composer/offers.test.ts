import { expect, test } from "bun:test";
import { againFor, dueFor } from "./offers";

const recent = ["Такси 45000", "Бензин 85000", "Такой-то 10"];

test("recent records: the empty field only when asked, typed words by their start", () => {
  expect(againFor("", recent, false)).toEqual([]);
  expect(againFor("", recent, true)).toEqual(recent);
  expect(againFor("так", recent, false)).toEqual(["Такси 45000", "Такой-то 10"]);
  expect(againFor("т", recent, false)).toEqual([]);
  expect(againFor("такси 4", recent, false)).toEqual([]);
});

const title = (d: { title: string }) => d.title;

test("payments due by the words of their name, either layout", () => {
  const due = [{ title: "Интернет" }];
  expect(dueFor("интер", due, title)).toHaveLength(1);
  expect(dueFor("bynth", due, title)).toHaveLength(1);
  expect(dueFor("кофе", due, title)).toHaveLength(0);
  expect(dueFor("и", due, title)).toHaveLength(0);
});
