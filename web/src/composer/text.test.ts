import { expect, test } from "bun:test";
import { incomeWord, namedAtEnd, names, parseEntry, read, regroup } from "./text";

test("an entry is a description and an amount, either way round", () => {
  expect(parseEntry("кофе 30000")).toEqual({ description: "кофе", amount: "30000" });
  expect(parseEntry("кофе 30 000")).toEqual({ description: "кофе", amount: "30000" });
  expect(parseEntry("30 000 обед с друзьями")).toEqual({
    description: "обед с друзьями",
    amount: "30000",
  });
  expect(parseEntry("такси 12,50")).toEqual({ description: "такси", amount: "12.50" });
  expect(parseEntry("кофе")).toBeNull();
  expect(parseEntry("30000")).toBeNull();
  expect(parseEntry("кофе 0")).toBeNull();
});

test("words that say money came in", () => {
  expect(incomeWord("зарплата")).toBe("зарплата");
  expect(incomeWord("Зарплату за май")).toBe("зарплата");
  expect(incomeWord("зп")).toBe("зарплата");
  expect(incomeWord("зарп")).toBe("зарплата");
  expect(incomeWord("премии")).toBe("премия");
  expect(incomeWord("кофе")).toBeNull();
  expect(incomeWord("про")).toBeNull();
});

test("a currency written by the amount", () => {
  expect(parseEntry("обед 12 eur", ["EUR", "USD"])).toEqual({
    description: "обед",
    amount: "12",
    currency: "EUR",
  });
  expect(parseEntry("кофе $5")).toEqual({ description: "кофе", amount: "5", currency: "USD" });
  expect(parseEntry("кофе 300₽")).toEqual({ description: "кофе", amount: "300", currency: "RUB" });
  expect(parseEntry("300 руб такси")).toEqual({
    description: "такси",
    amount: "300",
    currency: "RUB",
  });
  expect(parseEntry("30 000 сумка")).toEqual({ description: "сумка", amount: "30000" });
  expect(parseEntry("обед 12 usd")).toBeNull();
  expect(parseEntry("кофе 300 нал")).toBeNull();
});

test("what the last word names", () => {
  const accounts = [{ name: "Наличные" }, { name: "Карта Тинькофф" }, { name: "Карта Visa" }];
  expect(namedAtEnd("кофе 300 нал", accounts)).toEqual({
    named: [accounts[0]],
    rest: "кофе 300",
  });
  expect(namedAtEnd("такси тиньк", accounts)?.named).toEqual([accounts[1]]);
  expect(namedAtEnd("такси rfhnf", accounts)?.named).toEqual([accounts[1], accounts[2]]);
  expect(namedAtEnd("нал", accounts)).toBeNull();
  expect(namedAtEnd("кофе 300", accounts)).toBeNull();
  expect(namedAtEnd("кофе н", accounts)).toBeNull();
});

test("a line read whole: the account named last, before or after the amount", () => {
  const known = {
    accounts: [
      { id: "cash", name: "Наличные" },
      { id: "card", name: "Карта" },
    ],
    people: [],
    currencies: ["UZS", "USD"],
  };
  expect(read("такси 500 нал", known)).toMatchObject({
    description: "такси",
    amount: "500",
    named: ["cash"],
  });
  expect(read("такси нал 500", known)).toMatchObject({
    description: "такси",
    amount: "500",
    named: ["cash"],
  });
  expect(read("обед 12 usd", known)).toMatchObject({
    description: "обед",
    amount: "12",
    currency: "USD",
    named: [],
  });
  expect(read("  кофе ", known)).toMatchObject({ description: "кофе", named: [] });
});

const people = {
  accounts: [
    { id: "cash", name: "Наличные" },
    { id: "card", name: "Карта" },
  ],
  people: [
    { id: "sasha", name: "Саша" },
    { id: "bobur", name: "Бобур" },
  ],
  currencies: ["UZS"],
};

test("a word names in another form too", () => {
  expect(names("карты", "Карта")).toBe(true);
  expect(names("наличных", "Наличные")).toBe(true);
  expect(names("Саше", "Саша")).toBe(true);
  expect(names("на", "Наличные")).toBe(true);
  expect(names("кафе", "Карта")).toBe(false);
});

test("accounts named with a way: a transfer", () => {
  expect(read("с карты на нал 5000", people)).toMatchObject({
    description: "",
    amount: "5000",
    from: ["card"],
    to: ["cash"],
  });
  expect(read("5000 на карту", people)).toMatchObject({ amount: "5000", from: [], to: ["card"] });
  // A way to nothing named stays in the description.
  expect(read("обед на работе 300", people)).toMatchObject({
    description: "обед на работе",
    to: [],
  });
});

test("a person with a word of giving or getting: a debt", () => {
  expect(read("дал Саше 100000", people)).toMatchObject({
    description: "",
    amount: "100000",
    people: ["sasha"],
    direction: "to",
  });
  expect(read("взял у Бобура 50 на ремонт", people)).toMatchObject({
    people: ["bobur"],
    direction: "from",
  });
  expect(read("Саша вернул 300", people)).toMatchObject({ direction: "from" });
  expect(read("вернул Саше 300", people)).toMatchObject({ direction: "to" });
  // Without such a word a person is just in the description.
  expect(read("обед с Сашей 300", people)).toMatchObject({
    description: "обед с Сашей",
    people: [],
  });
  expect(read("получил зарплату 500", people)).toMatchObject({ people: [] });
});

test("the amount is grouped as it is typed, the caret kept", () => {
  const known = { accounts: [], people: [], currencies: ["UZS"] };
  const typed = (text: string, caret = text.length) => {
    const change = regroup(text, caret, known);
    if (!change) return null;
    const next = text.slice(0, change.from) + change.insert + text.slice(change.to);
    return { text: next, caret: change.caret };
  };
  expect(typed("кофе 30000")).toEqual({ text: "кофе 30 000", caret: 11 });
  expect(typed("30000 кофе", 5)).toEqual({ text: "30 000 кофе", caret: 6 });
  // Typing in the middle: the caret stays after the digit typed.
  expect(typed("кофе 1230 000", 9)).toEqual({ text: "кофе 1 230 000", caret: 10 });
  expect(typed("такси 12,50")).toBeNull();
  expect(typed("такси 1250,50")?.text).toBe("такси 1 250,50");
  // Only the amount: a year in the description stays as written.
  expect(typed("билет 2026 года 15000")?.text).toBe("билет 2026 года 15 000");
  expect(typed("кофе 30 000")).toBeNull();
  expect(typed("2026")).toBeNull();
  // Grouped while it was the amount, ungrouped once it is not.
  expect(typed("билет 2\u00a0026 года")?.text).toBe("билет 2026 года");
  expect(typed("билет 2\u00a0026 года 15000")?.text).toBe("билет 2026 года 15\u00a0000");
  // Spaces typed between digits are the person's: left as they are.
  expect(typed("тариф 2 026 года")).toBeNull();
});

test("an amount alone is one once the kind is picked", () => {
  const known = { accounts: [], people: [], currencies: ["UZS"] };
  expect(read("30000", known).amount).toBeUndefined();
  expect(read("30 000", known, true)).toMatchObject({ description: "", amount: "30000" });
});
