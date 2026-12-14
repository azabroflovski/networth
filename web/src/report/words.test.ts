import { expect, test } from "bun:test";
import { capital } from "./words";

test("a period's words start a sentence", () => {
  expect(capital("за ноябрь")).toBe("За ноябрь");
});
