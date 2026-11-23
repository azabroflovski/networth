import type { components, paths } from "./schema";

type Schemas = components["schemas"];

export type Account = Schemas["Account"];
export type AccountActivity = Schemas["AccountActivity"];
export type ActivityEvent = Schemas["ActivityEvent"];
export type BudgetReport = Schemas["BudgetReport"];
export type IncomeExpenseReport = Schemas["IncomeExpenseReport"];
export type TransactionTotals = Schemas["TransactionTotals"];
export type Suggestion = Schemas["Suggestion"];
export type Invitation = Schemas["Invitation"];
export type Member = Schemas["Member"];
export type Category = Schemas["Category"];
export type Currency = Schemas["Currency"];
export type Entry = Schemas["Entry"];
export type Tag = Schemas["Tag"];
export type Transaction = Schemas["Transaction"];
export type TransactionDebt = Schemas["TransactionDebt"];
export type AccountRemoval = Schemas["AccountRemoval"];
export type TransactionInput = Schemas["TransactionInput"];
export type User = Schemas["User"];
export type Workspace = Schemas["Workspace"];
export type NetWorthReport = Schemas["NetWorthReport"];
export type NetWorthHistory = Schemas["NetWorthHistory"];
export type Person = Schemas["Person"];
export type Recurring = Schemas["Recurring"];
export type RecurringInput = Schemas["RecurringInput"];
export type DuePayment = { recurring: Recurring; due_on: string };
export type Session = Schemas["Session"];
export type JobStatus = Schemas["JobStatus"];
export type Rates = Schemas["Rates"];
export type Rate = Schemas["Rate"];
export type Total = Schemas["Total"];
export type RateSource = Schemas["RateSource"];
export type SourceRates = Schemas["SourceRates"];
export type RecurringCosts = {
  expense: Schemas["RecurringCostsSide"];
  income: Schemas["RecurringCostsSide"];
};
export type Provider = Schemas["Provider"];
export type Identity = Schemas["Identity"];
export type NewWorkspace =
  paths["/api/workspaces"]["post"]["requestBody"]["content"]["application/json"];
export type CategoryMonths = Schemas["CategoryMonths"];
