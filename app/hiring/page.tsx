import Link from "next/link";
import { exec } from "@/lib/db";

export const dynamic = "force-dynamic";

type Row = Record<string, unknown>;
const n = (v: unknown) => Number(v ?? 0);
const count = (v: unknown) => n(v).toLocaleString("en-US");
const usd = (v: unknown) => `$${n(v).toLocaleString("en-US", { maximumFractionDigits: 0 })}`;
const ROLES = ["Software Engineering", "Nursing", "Data & BI Analysis", "Sales & Business Development", "Finance & Accounting", "Marketing & Communications"];

export default async function Hiring({ searchParams }: { searchParams: Promise<{ role?: string }> }) {
  const { role: roleParam } = await searchParams;
  const role = ROLES.includes(roleParam ?? "") ? roleParam! : null;
  const roleWhere = role ? "WHERE role_family = $1" : "";
  const args = role ? [role] : [];

  const [funnel, ttf, cost, channels, trend] = await Promise.all([
    exec(`SELECT * FROM analytics.hiring_funnel ${roleWhere} ORDER BY role_family`, args),
    exec(`SELECT role_family, filled, median_days_to_fill FROM analytics.hiring_time_to_fill WHERE state_code IS NULL ${role ? "AND role_family = $1" : ""} ORDER BY median_days_to_fill DESC`, args),
    exec(`SELECT pay_listed, sum(requisitions) requisitions, sum(spend_usd) spend, sum(qualified_applicants) qualified,
                 round(sum(spend_usd) / nullif(sum(qualified_applicants), 0), 2) cost_per_qualified
          FROM analytics.hiring_cost_per_qualified WHERE role_family IS NOT NULL AND pay_listed IS NOT NULL ${role ? "AND role_family = $1" : ""}
          GROUP BY pay_listed ORDER BY pay_listed DESC`, args),
    exec(role
      ? `SELECT a.channel, count(*) applications, round(100.0 * avg(a.is_qualified::int), 1) qualified_rate_pct
         FROM hiring.applications a JOIN hiring.requisitions r USING (requisition_id) WHERE r.role_family = $1 GROUP BY 1 ORDER BY 3 DESC`
      : `SELECT channel, applications, qualified_rate_pct FROM analytics.hiring_channel_quality ORDER BY qualified_rate_pct DESC`, args),
    exec(`SELECT (s.snapshot_date - r.opened_at) AS day, round(100.0 * sum(s.applies) / nullif(sum(s.views), 0), 1) AS rate, sum(s.views) views
          FROM hiring.engagement_snapshots s JOIN hiring.requisitions r USING (job_id) ${role ? "WHERE r.role_family = $1" : ""}
          GROUP BY 1 HAVING (s.snapshot_date - r.opened_at) BETWEEN 1 AND 30 ORDER BY 1`, args),
  ]);

  const tot = funnel.reduce((a: Record<string, number>, r: Row) => {
    for (const k of ["requisitions", "applications", "qualified", "interviews", "offers", "hires"]) a[k] = (a[k] ?? 0) + n(r[k]);
    return a;
  }, {});
  const stages: [string, string][] = [["applications", "Applied"], ["qualified", "Qualified (rubric 4+)"], ["interviews", "Interviewed"], ["offers", "Offered"], ["hires", "Hired"]];
  const maxTtf = Math.max(1, ...ttf.map((r) => n(r.median_days_to_fill)));
  const maxCh = Math.max(1, ...channels.map((r) => n(r.qualified_rate_pct)));
  const maxTrend = Math.max(1, ...trend.map((r) => n(r.rate)));

  return (
    <div className="page">
      <div className="sample-banner" role="note">
        <strong>Sample data.</strong> LinkedIn postings don&apos;t say who was hired. This dashboard shows what Harbor Talent Partners could
        track once it adds the recommended applicant-tracking tables (schema <code>hiring</code>). Every row here is generated
        sample data tied to real postings; replace it with ATS exports before drawing conclusions.
      </div>
      <div className="page-head">
        <h1>Which postings turn into hires, how fast, and at what cost?</h1>
      </div>
      <nav className="role-filter" aria-label="Role family">
        <Link href="/hiring" className={!role ? "on" : ""}>All roles</Link>
        {ROLES.map((r) => <Link key={r} href={`/hiring?role=${encodeURIComponent(r)}`} className={role === r ? "on" : ""}>{r}</Link>)}
      </nav>

      <section className="kpis">
        <div className="kpi"><span className="kv">{count(tot.requisitions)}</span><span className="kl">openings (requisitions)</span></div>
        <div className="kpi"><span className="kv">{tot.applications ? `${Math.round((100 * tot.qualified) / tot.applications)}%` : "—"}</span><span className="kl">of applicants qualified</span></div>
        <div className="kpi"><span className="kv">{tot.hires ? Math.round(tot.applications / tot.hires) : "—"}</span><span className="kl">applications per hire</span></div>
        <div className="kpi"><span className="kv">{count(tot.hires)}</span><span className="kl">hires</span></div>
      </section>

      <div className="grid">
        <section className="panel">
          <header><h3>Hiring funnel</h3><p>Applicants at each stage</p></header>
          <ul className="bars">
            {stages.map(([k, label]) => (
              <li key={k}><span className="blabel">{label}</span>
                <span className="btrack"><span className="bar" style={{ width: `${(100 * (tot[k] ?? 0)) / Math.max(1, tot.applications)}%` }} /></span>
                <span className="bval">{count(tot[k])}</span></li>
            ))}
          </ul>
        </section>
        <section className="panel">
          <header><h3>Time to fill</h3><p>Median days from opening to accepted offer</p></header>
          <ul className="bars">
            {ttf.map((r) => (
              <li key={String(r.role_family)}><span className="blabel">{String(r.role_family)}</span>
                <span className="btrack"><span className="bar" style={{ width: `${(100 * n(r.median_days_to_fill)) / maxTtf}%` }} /></span>
                <span className="bval">{n(r.median_days_to_fill)} d</span></li>
            ))}
          </ul>
        </section>
        <section className="panel">
          <header><h3>Cost per qualified applicant</h3><p>Promotion spend ÷ qualified applicants</p></header>
          <ul className="bars">
            {cost.map((r) => (
              <li key={String(r.pay_listed)}><span className="blabel">{r.pay_listed ? "Pay listed in ad" : "No pay in ad"}</span>
                <span className="btrack"><span className="bar" style={{ width: `${(100 * n(r.cost_per_qualified)) / Math.max(1, ...cost.map((x) => n(x.cost_per_qualified)))}%` }} /></span>
                <span className="bval">{usd(r.cost_per_qualified)}</span></li>
            ))}
          </ul>
        </section>
        <section className="panel">
          <header><h3>Applicant quality by channel</h3><p>Share of applicants who meet the rubric</p></header>
          <ul className="bars">
            {channels.map((r) => (
              <li key={String(r.channel)}><span className="blabel">{String(r.channel)}</span>
                <span className="btrack"><span className="bar" style={{ width: `${(100 * n(r.qualified_rate_pct)) / maxCh}%` }} /></span>
                <span className="bval">{n(r.qualified_rate_pct)}%</span></li>
            ))}
          </ul>
        </section>
        <section className="panel wide2">
          <header><h3>Response over the first 30 days</h3><p>Applications per 100 views, by day since the posting opened</p></header>
          <div className="spark">
            {trend.map((r) => (
              <span key={String(r.day)} className="spark-col" title={`Day ${r.day}: ${r.rate} per 100 views`}>
                <span className="spark-bar" style={{ height: `${(100 * n(r.rate)) / maxTrend}%` }} />
              </span>
            ))}
          </div>
          <p className="axis-note">Day 1 to day 30. Needs dated engagement snapshots, which LinkedIn&apos;s one-off export doesn&apos;t include.</p>
        </section>
      </div>
    </div>
  );
}
