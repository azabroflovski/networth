import { ws } from "./path";
import { api, query } from "@/lib/api/client";
import type {
  BudgetReport,
  CategoryMonths,
  IncomeExpenseReport,
  NetWorthHistory,
  NetWorthReport,
} from "@/lib/api/types";

// `accountIds`: only operations touching these accounts; all when none.
// `into`: all in that currency, by the rates (the report's `conversion`).
export async function incomeExpense(
  from: string,
  to: string,
  accountIds?: string[],
  into?: string,
) {
  const { report } = await api<{ report: IncomeExpenseReport }>(
    "GET",
    `${ws()}/reports/income-expense${query({ from, to, account_ids: accountIds, in: into })}`,
  );
  return report;
}

export async function budgetReport(month: string, into?: string) {
  const { report } = await api<{ report: BudgetReport }>(
    "GET",
    `${ws()}/reports/budget${query({ month, in: into })}`,
  );
  return report;
}

// A category month by month: spent (or received) per currency, the limit then.
export async function categoryMonths(id: string, months = 6, into?: string) {
  const { report } = await api<{ report: CategoryMonths }>(
    "GET",
    `${ws()}/reports/categories/${id}${query({ months, in: into })}`,
  );
  return report;
}

// Net worth at the end of each of the last `months` months, the last on `to`,
// and the day history begins.
export async function netWorthHistory(
  to: string,
  months = 12,
  accountIds?: string[],
  into?: string,
) {
  const { report } = await api<{ report: NetWorthHistory }>(
    "GET",
    `${ws()}/reports/net-worth/history${query({ to, months, account_ids: accountIds, in: into })}`,
  );
  return report;
}

export async function netWorthOn(on: string, accountIds?: string[], into?: string) {
  const { report } = await api<{ report: NetWorthReport }>(
    "GET",
    `${ws()}/reports/net-worth${query({ on, account_ids: accountIds, in: into })}`,
  );
  return report;
}

// The net worth today estimated in another currency than the base.
export async function netWorthTotalIn(currency: string) {
  const { report } = await api<{ report: NetWorthReport }>(
    "GET",
    `${ws()}/reports/net-worth${query({ in: currency })}`,
  );
  return report.total;
}
