import { expect, test } from "bun:test";
import { sentences } from "./sentences";

test("one sentence has no full stop; several keep theirs", () => {
  expect(sentences("Не удалось обновить курсы", "")).toBe("Не удалось обновить курсы");
  expect(sentences("Не удалось обновить курсы", "Попробуем снова в 09:21")).toBe(
    "Не удалось обновить курсы. Попробуем снова в 09:21.",
  );
  expect(
    sentences("Нетворс к 31 дек. будет около 143,7 тыс.", "Платежи без суммы не учтены: 1"),
  ).toBe("Нетворс к 31 дек. будет около 143,7 тыс. Платежи без суммы не учтены: 1.");
});
