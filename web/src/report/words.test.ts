import { expect, test } from "bun:test";
import { capital, sentence } from "./words";

test("one full stop at the end, even after an abbreviated amount", () => {
  expect(sentence("Нетворс вырос на 143,7 тыс.")).toBe("Нетворс вырос на 143,7 тыс.");
  expect(sentence("Расходы как в октябре")).toBe("Расходы как в октябре.");
  expect(capital("за ноябрь")).toBe("За ноябрь");
});
