import type { components } from "./schema";

type Schemas = components["schemas"];

export type Account = Schemas["Account"];
export type Category = Schemas["Category"];
export type Entry = Schemas["Entry"];
export type Tag = Schemas["Tag"];
export type Transaction = Schemas["Transaction"];
export type Workspace = Schemas["Workspace"];
export type NetWorthReport = Schemas["NetWorthReport"];
