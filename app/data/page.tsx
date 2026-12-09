import { unstable_cache } from "next/cache";
import { exec } from "@/lib/db";

export const dynamic = "force-dynamic";

type Row = Record<string, unknown>;
const n = (v: unknown) => Number(v ?? 0);
const fmt = (v: unknown, unit: unknown) => (unit === "%" ? `${n(v)}%` : `${n(v).toLocaleString("en-US")} ${unit}`);

// These views scan every raw table, so they are slow on Supabase's free tier. The raw files never change,
// so the results are cached and the SQL re-runs at most every 10 minutes. The market dashboard stays fully live.
// Queries run one after another so this page never holds more than one database connection.
const loadDataQuality = unstable_cache(
  async () => {
    const score = await exec(`SELECT * FROM analytics.data_quality_scorecard ORDER BY id`, []);
    const audit = await exec(`SELECT * FROM core.load_audit`, []);
    const states = await exec(`SELECT * FROM analytics.pay_disclosure_2024_vs_2026 ORDER BY change_pts DESC`, []).catch(() => [] as Row[]);
    return [score, audit, states] as const;
  },
  ["data-quality-v1"],
  { revalidate: 600 },
);

export default async function DataQuality() {
  const [score, audit, states] = await loadDataQuality();
  return (
    <div className="page">
      <div className="page-head">
        <h1>What was wrong with the data, and what we did</h1>
        <p className="lede">Measured on the 11 files as delivered (schema <code>linkedin_raw</code>), and fixed in the redesigned model (schema <code>core</code>).</p>
      </div>
      <section className="panel table-panel">
        <header><h3>Data-quality scorecard</h3><p>analytics.data_quality_scorecard</p></header>
        <div className="table-scroll">
          <table>
            <thead><tr><th>Area</th><th>Problem</th><th className="num">Measured</th><th>What the redesign does</th></tr></thead>
            <tbody>{score.map((r) => (<tr key={String(r.id)}><td>{String(r.area)}</td><td>{String(r.issue)}</td><td className="num">{fmt(r.value, r.unit)}</td><td>{String(r.fix)}</td></tr>))}</tbody>
          </table>
        </div>
      </section>
      <section className="panel table-panel">
        <header><h3>Raw rows vs redesigned rows</h3><p>core.load_audit: the difference is duplicates and orphans dropped by the foreign keys</p></header>
        <table>
          <thead><tr><th>Item</th><th className="num">Raw</th><th className="num">Redesigned</th></tr></thead>
          <tbody>{audit.map((r) => (<tr key={String(r.item)}><td>{String(r.item)}</td><td className="num">{n(r.raw_rows).toLocaleString()}</td><td className="num">{n(r.core_rows).toLocaleString()}</td></tr>))}</tbody>
        </table>
      </section>
      {states.length > 0 && (
        <section className="panel table-panel">
          <header><h3>Pay disclosure, 2024 vs 2026</h3><p>Share of postings that state pay; 2026 snapshot added in schema market_2026</p></header>
          <table>
            <thead><tr><th>State</th><th>Pay-range law</th><th className="num">2024</th><th className="num">2026</th><th className="num">Change</th></tr></thead>
            <tbody>{states.map((r) => (<tr key={String(r.state_code)}><td>{String(r.state_name)}</td><td>{String(r.pay_range_law)}</td>
              <td className="num">{n(r.pct_with_pay_2024)}%</td><td className="num">{n(r.pct_with_pay_2026)}%</td>
              <td className="num">{n(r.change_pts) > 0 ? "+" : ""}{n(r.change_pts)} pts</td></tr>))}</tbody>
          </table>
        </section>
      )}
    </div>
  );
}
