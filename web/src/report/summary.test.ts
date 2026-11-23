import { describe, expect, test } from "bun:test";
import type { DuePayment, NetWorthReport } from "@/lib/api/types";
import {
  ahead,
  comparison,
  flow,
  mostOfRise,
  pace,
  percentChange,
  perMonth,
  rows,
  series,
} from "./summary";

describe("comparison", () => {
  test("the current month against the same days of the one before", () => {
    expect(comparison({ from: "2026-11-01", to: "2026-11-30" }, "2026-11-15")).toEqual({
      kind: "days",
      current: { from: "2026-11-01", to: "2026-11-15" },
      previous: { from: "2026-10-01", to: "2026-10-15" },
    });
  });

  test("days past the end of a shorter month stop at its end", () => {
    expect(comparison({ from: "2026-03-01", to: "2026-03-31" }, "2026-03-30")?.previous).toEqual({
      from: "2026-02-01",
      to: "2026-02-28",
    });
  });

  test("a past month against the whole month before; other periods against nothing", () => {
    expect(comparison({ from: "2026-10-01", to: "2026-10-31" }, "2026-11-15")?.kind).toBe("month");
    expect(comparison({ from: "2026-10-01", to: "2026-10-15" }, "2026-11-15")).toBeNull();
    expect(comparison({ from: "2026-12-01", to: "2026-12-31" }, "2026-11-15")).toBeNull();
  });
});

test("percent change, none without anything before", () => {
  expect(percentChange("88", "100", 0)).toBe(-12);
  expect(percentChange("100", "0", 0)).toBeNull();
});

describe("flow", () => {
  test("what is left of the income", () => {
    expect(flow("21011730", "7144824", 0)).toEqual({
      left: "13866906",
      keptPercent: 65,
    });
  });

  test("more went than came: left is negative, nothing kept", () => {
    expect(flow("100.00", "130.00", 2)).toEqual({ left: "-30.00", keptPercent: null });
    expect(flow("0", "50", 0).keptPercent).toBeNull();
  });
});

const cat = (id: string | null, total: string, subs: [string, string][] = []) => ({
  category_id: id,
  name: id,
  total,
  subcategories: subs.map(([sub, t]) => ({ category_id: sub, name: sub, total: t })),
});

describe("rows", () => {
  test("largest first, with shares; nothing spent left out", () => {
    const list = rows([cat("taxi", "250"), cat(null, "750"), cat("gifts", "0")], 0, "No category");
    expect(list.map((r) => [r.id, r.name, r.share])).toEqual([
      [null, "No category", 75],
      ["taxi", "taxi", 25],
    ]);
    expect(list[0]!.change).toBeNull();
  });

  test("subcategories largest first, empty ones left out", () => {
    const [home] = rows(
      [
        cat("home", "300", [
          ["rent", "100"],
          ["bills", "200"],
          ["net", "0"],
        ]),
      ],
      0,
      "",
    );
    expect(home!.subs.map((sub) => sub.id)).toEqual(["bills", "rent"]);
  });

  test("the change on the period before", () => {
    const before = [cat("food", "100"), cat("cafe", "100"), cat("taxi", "100"), cat("fun", "100")];
    const now = [
      cat("food", "109"),
      cat("cafe", "420"),
      cat("taxi", "92"),
      cat("fun", "101"),
      cat("new", "50"),
    ];
    const change = Object.fromEntries(rows(now, 0, "", { before }).map((r) => [r.id, r.change]));
    expect(change).toEqual({
      food: { kind: "percent", percent: 9, up: true },
      cafe: { kind: "times", times: 4 },
      taxi: { kind: "percent", percent: 8, up: false },
      fun: { kind: "same" },
      new: null,
    });
  });

  test("a limit: what is left, how far over, ahead of the month; one with nothing spent stays", () => {
    const budgets = [
      { category_id: "food", name: "food", limit: "1400", remaining: "-140", percent: 110 },
      { category_id: "cafe", name: "cafe", limit: "1000", remaining: "200", percent: 80 },
      { category_id: "taxi", name: "taxi", limit: "600", remaining: "600", percent: 0 },
    ];
    const list = rows([cat("food", "1540"), cat("cafe", "800")], 0, "", { budgets, elapsed: 50 });
    expect(list.map((r) => [r.id, r.total, r.limit])).toEqual([
      ["food", "1540", { amount: "1400", left: "140", over: true, ahead: false }],
      ["cafe", "800", { amount: "1000", left: "200", over: false, ahead: true }],
      ["taxi", "0", { amount: "600", left: "600", over: false, ahead: false }],
    ]);
  });
});

const point = (on: string, assets: string) =>
  ({
    on,
    currencies: [{ currency: "UZS", assets, liabilities: "0", owed: "0", net: assets }],
  }) as NetWorthReport;

test("series starts at the first month with money", () => {
  expect(
    series([point("2026-08-31", "0"), point("2026-09-30", "5"), point("2026-10-31", "7")], "UZS"),
  ).toEqual([
    { on: "2026-09-30", value: "5" },
    { on: "2026-10-31", value: "7" },
  ]);
});

const due = (type: "expense" | "income" | "transfer", amount: string | null, currency = "UZS") =>
  ({ due_on: "2026-11-28", recurring: { type, amount, currency } }) as DuePayment;

test("ahead: out and in; a transfer changes nothing; no amount is counted, not added", () => {
  const list = [
    due("expense", "45.00"),
    due("income", "500.00"),
    due("expense", null),
    due("transfer", "10.00"),
    due("expense", "9.00", "USD"),
  ];
  expect(ahead(list, "UZS", 2)).toEqual({
    payments: 3,
    unknown: 1,
    out: "45.00",
    in: "500.00",
    change: "455.00",
  });
});

test("most of a rise: the category with at least a third of it", () => {
  const before = [cat("food", "100"), cat("home", "100")];
  expect(mostOfRise([cat("food", "160"), cat("home", "110")], before, 0)).toBe("food");
  expect(mostOfRise([cat("food", "90"), cat("home", "100")], before, 0)).toBeNull();
  const spread = [cat("a", "10"), cat("b", "10"), cat("c", "10"), cat("d", "10")];
  expect(mostOfRise(spread, [], 0)).toBeNull();
});

describe("pace", () => {
  // Grew by 10 a month before the last point.
  const points = ["100", "110", "120", "130"].map((value) => ({ value }));

  test("a whole month against the months before", () => {
    expect(pace(points, "15", 0, false)).toBe("faster");
    expect(pace(points, "10", 0, false)).toBe("usual");
    expect(pace(points, "5", 0, false)).toBe("slower");
  });

  test("a month still going only when it already beat a usual one", () => {
    expect(pace(points, "11", 0, true)).toBe("already");
    expect(pace(points, "5", 0, true)).toBeNull();
  });

  test("nothing to say: too few months, or it fell", () => {
    expect(pace(points.slice(1), "15", 0, false)).toBeNull();
    expect(pace(points, "-5", 0, false)).toBeNull();
  });
});

test("an amount a month over a number of days", () => {
  expect(perMonth("3044", 100, 0)).toBe("926");
  expect(perMonth("-120000.00", 365, 2)).toBe("-10007.67");
});
