// Builds parameterized SQL over analytics.v_postings. User values only ever enter as $n
// parameters; inline() renders a readable copy for display, never for execution.
import type { Filters } from "./parse";

export function buildWhere(f: Filters) {
  const params: unknown[] = [];
  const p = (v: unknown) => { params.push(v); return `$${params.length}`; };
  const list = (vals: unknown[]) => vals.map(p).join(", ");
  const where: { clause: string; key: string }[] = [];

  if (f.states.length) where.push({ key: "location", clause: `v.state_code IN (${list(f.states)})` });
  if (f.salaryMin != null && f.salaryMax != null) where.push({ key: "salary", clause: `v.pay_eligible AND v.annual_mid BETWEEN ${p(f.salaryMin)} AND ${p(f.salaryMax)}` });
  else if (f.salaryMin != null) where.push({ key: "salary", clause: `v.pay_eligible AND v.annual_mid >= ${p(f.salaryMin)}` });
  else if (f.salaryMax != null) where.push({ key: "salary", clause: `v.pay_eligible AND v.annual_mid <= ${p(f.salaryMax)}` });
  if (f.levels.length) where.push({ key: "level", clause: `v.experience_level IN (${list(f.levels)})` });
  if (f.roles.length) where.push({ key: "role", clause: `v.role_family IN (${list(f.roles)})` });
  if (f.remote != null) where.push({ key: "remote", clause: `v.is_remote_flagged = ${p(f.remote)}` });
  if (f.workTypes.length) where.push({ key: "workType", clause: `v.work_type IN (${list(f.workTypes)})` });
  if (f.industries.length)
    where.push({ key: "industry", clause: `v.job_id IN (\n    SELECT pi.job_id FROM core.posting_industries pi JOIN core.industries i USING (industry_id)\n    WHERE ${f.industries.map((x) => `i.industry_name ILIKE ${p(`%${x}%`)}`).join(" OR ")}\n  )` });
  if (f.companies.length) where.push({ key: "company", clause: `(${f.companies.map((c) => `v.company_name ILIKE ${p(`%${c}%`)}`).join(" OR ")})` });
  for (const t of f.titleTerms) where.push({ key: "title", clause: `v.title ILIKE ${p(`%${t}%`)}` });
  if (f.payListed === true) where.push({ key: "payListed", clause: `v.pay_visibility <> 'No pay listed'` });
  if (f.payListed === false) where.push({ key: "payListed", clause: `v.pay_visibility = 'No pay listed'` });
  if (f.appTypes.length) where.push({ key: "appType", clause: `v.application_type IN (${list(f.appTypes)})` });
  if (f.excludeStaffing) where.push({ key: "staffing", clause: `NOT v.posted_by_staffing_agency` });
  const sql = where.length ? `WHERE ${where.map((w) => w.clause).join("\n  AND ")}` : "";
  return { sql, params, clauses: where };
}

const ORDER = {
  pay_desc: "(CASE WHEN v.pay_eligible THEN v.annual_mid END) DESC NULLS LAST, v.listed_at DESC",
  pay_asc: "(CASE WHEN v.pay_eligible THEN v.annual_mid END) ASC NULLS LAST, v.listed_at DESC",
  recent: "v.listed_at DESC",
  engagement: "(v.applies::numeric / NULLIF(v.views, 0)) DESC NULLS LAST, v.views DESC",
};

const ENG = `round(100.0 * sum(v.applies) FILTER (WHERE v.engagement_eligible)
          / nullif(sum(v.views) FILTER (WHERE v.engagement_eligible), 0), 1)`;
const PCT = (q: number) => `percentile_cont(${q}) WITHIN GROUP (ORDER BY v.annual_mid) FILTER (WHERE v.pay_eligible)`;

export function buildQueries(f: Filters) {
  const w = buildWhere(f);
  const W = w.sql ? `\n${w.sql}` : "";
  const oneState = f.states.length === 1;
  const queries: Record<string, string> = {
    postings:
      `SELECT v.job_id, v.title, v.company_name, v.city, v.state_code, v.experience_level, v.role_family,\n` +
      `       v.is_remote_flagged, v.annual_min, v.annual_mid, v.annual_max, v.pay_source, v.pay_visibility,\n` +
      `       v.application_type, v.views, v.applies, v.job_posting_url, v.listed_at\nFROM analytics.v_postings v${W}\nORDER BY ${ORDER[f.sort]}\nLIMIT 100;`,
    summary:
      `SELECT count(*) AS postings,\n       count(DISTINCT v.company_id) AS companies,\n` +
      `       count(*) FILTER (WHERE v.pay_eligible) AS with_pay,\n` +
      `       ${PCT(0.25)} AS p25,\n       ${PCT(0.5)} AS median,\n       ${PCT(0.75)} AS p75,\n` +
      `       count(*) FILTER (WHERE v.engagement_eligible) AS engagement_postings,\n       ${ENG} AS apps_per_100_views\n` +
      `FROM analytics.v_postings v${W};`,
    by_level:
      `SELECT v.experience_level, count(*) AS postings, count(*) FILTER (WHERE v.pay_eligible) AS with_pay,\n` +
      `       ${PCT(0.25)} AS p25,\n       ${PCT(0.5)} AS median,\n       ${PCT(0.75)} AS p75,\n       ${ENG} AS apps_per_100_views\n` +
      `FROM analytics.v_postings v${W}\nGROUP BY v.experience_level;`,
    pay_visibility:
      `SELECT v.pay_visibility, count(*) FILTER (WHERE v.engagement_eligible) AS engagement_postings,\n       ${ENG} AS apps_per_100_views\n` +
      `FROM analytics.v_postings v${W}\nGROUP BY v.pay_visibility;`,
    application_type:
      `SELECT v.application_type, count(*) FILTER (WHERE v.engagement_eligible) AS engagement_postings,\n       ${ENG} AS apps_per_100_views\n` +
      `FROM analytics.v_postings v${W}\nGROUP BY v.application_type;`,
    by_function:
      `SELECT jf.function_name, count(*) AS postings, count(*) FILTER (WHERE v.engagement_eligible) AS engagement_postings,\n       ${ENG} AS apps_per_100_views\n` +
      `FROM analytics.v_postings v\nJOIN core.posting_functions pf ON pf.job_id = v.job_id\nJOIN core.job_functions jf ON jf.function_code = pf.function_code${W}\n` +
      `GROUP BY jf.function_name\nHAVING count(*) FILTER (WHERE v.engagement_eligible) >= 20\nORDER BY postings DESC\nLIMIT 10;`,
    by_place: oneState
      ? `SELECT coalesce(v.city, 'Unspecified') AS place, count(*) AS postings,\n       ${PCT(0.5)} AS median\nFROM analytics.v_postings v${W}\nGROUP BY 1\nORDER BY postings DESC\nLIMIT 10;`
      : `SELECT coalesce(v.state_name, 'Unknown') AS place, v.state_code, count(*) AS postings,\n       ${PCT(0.5)} AS median\nFROM analytics.v_postings v${W}\nGROUP BY 1, 2\nORDER BY postings DESC\nLIMIT 10;`,
    top_companies:
      `SELECT v.company_name, bool_or(v.posted_by_staffing_agency) AS staffing_agency, count(*) AS postings,\n       ${PCT(0.5)} AS median\n` +
      `FROM analytics.v_postings v${W}\nGROUP BY v.company_name\nORDER BY postings DESC\nLIMIT 10;`,
  };
  return { queries, params: w.params, clauses: w.clauses };
}

export function inline(sql: string, params: unknown[]): string {
  return sql.replace(/\$(\d+)/g, (_, i) => {
    const v = params[Number(i) - 1];
    if (typeof v === "number") return String(v);
    if (typeof v === "boolean") return v ? "TRUE" : "FALSE";
    return `'${String(v).replace(/'/g, "''")}'`;
  });
}
