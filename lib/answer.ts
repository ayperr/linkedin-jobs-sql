// Shared handler: question/filters in, dashboard data out. `exec` runs SQL (node-postgres on the server).
import { Chip, describe, emptyFilters, Filters, parseQuestion, Span } from "./parse";
import { buildQueries, inline } from "./sql";
import { APPLICATION_TYPES, LEVELS, ROLE_FAMILIES, STATES, WORK_TYPES } from "./vocab";

export type Exec = (sql: string, params: unknown[]) => Promise<Record<string, unknown>[]>;
export type AskRequest = { question?: string; filters?: Partial<Filters> };
export type AskResponse = {
  question: string; filters: Filters; chips: Chip[]; spans: Span[]; unused: string[];
  clauses: { key: string; sql: string }[]; sql: Record<string, string>;
  data: Record<string, Record<string, unknown>[]>; ms: number; parser: "rules" | "ai";
};

const strs = (v: unknown, allowed?: readonly string[], max = 30) =>
  Array.isArray(v) ? v.filter((x): x is string => typeof x === "string" && x.length < 80 && (!allowed || allowed.includes(x))).slice(0, max) : [];
const num = (v: unknown) => (typeof v === "number" && Number.isFinite(v) && v >= 0 && v < 5_000_000 ? Math.round(v) : null);
const bool = (v: unknown) => (typeof v === "boolean" ? v : null);

// whitelist everything that arrives from the client
export function sanitize(input: Partial<Filters> | undefined): Filters {
  const f = emptyFilters();
  if (!input || typeof input !== "object") return f;
  f.states = strs(input.states, Object.keys(STATES));
  f.salaryMin = num(input.salaryMin);
  f.salaryMax = num(input.salaryMax);
  f.levels = strs(input.levels, LEVELS) as Filters["levels"];
  f.roles = strs(input.roles, ROLE_FAMILIES);
  f.remote = bool(input.remote);
  f.workTypes = strs(input.workTypes, WORK_TYPES);
  f.industries = strs(input.industries, undefined, 5);
  f.companies = strs(input.companies, undefined, 5);
  f.titleTerms = strs(input.titleTerms, undefined, 5);
  f.payListed = bool(input.payListed);
  f.appTypes = strs(input.appTypes, APPLICATION_TYPES);
  f.excludeStaffing = input.excludeStaffing === true;
  f.sort = (["pay_asc", "recent", "engagement"] as const).find((s) => s === input.sort) ?? "pay_desc";
  return f;
}

export async function answer(req: AskRequest, exec: Exec, parser: "rules" | "ai" = "rules", aiFilters?: Partial<Filters>): Promise<AskResponse> {
  const t0 = Date.now();
  const question = (req.question ?? "").slice(0, 500);
  let filters: Filters, spans: Span[] = [], unused: string[] = [];
  if (aiFilters) filters = sanitize(aiFilters);
  else if (req.filters) filters = sanitize(req.filters);
  else {
    const parsed = parseQuestion(question);
    filters = sanitize(parsed.filters);
    spans = parsed.spans;
    unused = parsed.unused;
  }
  const { queries, params, clauses } = buildQueries(filters);
  const names = Object.keys(queries);
  const results = await Promise.all(names.map((n) => exec(queries[n], params)));
  const data: AskResponse["data"] = {};
  const sql: Record<string, string> = {};
  names.forEach((n, i) => { data[n] = results[i]; sql[n] = inline(queries[n], params); });
  return {
    question, filters, chips: describe(filters), spans, unused,
    clauses: clauses.map((c) => ({ key: c.key, sql: inline(c.clause, params) })), sql, data,
    ms: Date.now() - t0, parser,
  };
}
