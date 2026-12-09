"use client";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import type { AskRequest, AskResponse } from "@/lib/answer";
import { clearKey, type FilterKey } from "@/lib/parse";
import { APPLICATION_LABEL } from "@/lib/vocab";

type Row = Record<string, unknown>;
type Props = { run: (req: AskRequest & { useAI?: boolean }) => Promise<AskResponse>; aiEnabled?: boolean };

const EXAMPLES = [
  "Senior software engineer jobs in California",
  "Data analyst jobs in Texas that list pay",
  "Registered nurses in Florida at hospitals, $40/hr or more",
  "Remote marketing roles with no pay listed",
  "Sales jobs that apply on the company website",
];
const LEVEL_ORDER = ["Internship", "Entry level", "Associate", "Mid-Senior level", "Director", "Executive", "Unknown"];
const VIS_ORDER = ["Pay field", "Pay in description only", "No pay listed"];

const n = (v: unknown) => Number(v ?? 0);
const money = (v: unknown) => (v == null ? "—" : `$${Math.round(n(v) / 1000)}k`);
const count = (v: unknown) => n(v).toLocaleString("en-US");
const pct = (a: number, b: number) => (b ? `${Math.round((a / b) * 100)}%` : "—");
const rate = (v: unknown) => (v == null ? "—" : n(v).toFixed(1));

function useTip() {
  const [tip, setTip] = useState<{ x: number; y: number; lines: string[] } | null>(null);
  const bind = (lines: string[]) => ({
    onMouseMove: (e: React.MouseEvent) => setTip({ x: e.clientX, y: e.clientY, lines }),
    onMouseLeave: () => setTip(null),
    onFocus: (e: React.FocusEvent) => { const r = (e.target as HTMLElement).getBoundingClientRect(); setTip({ x: r.left + r.width / 2, y: r.top, lines }); },
    onBlur: () => setTip(null),
    tabIndex: 0,
  });
  const node = tip ? (
    <div className="tip" style={{ left: tip.x, top: tip.y }} role="tooltip">
      {tip.lines.map((l, i) => (i === 0 ? <strong key={i}>{l}</strong> : <div key={i}>{l}</div>))}
    </div>
  ) : null;
  return { bind, node };
}
type Tip = ReturnType<typeof useTip>;

function Highlighted({ res, live }: { res: AskResponse; live: Set<string> }) {
  const parts: React.ReactNode[] = [];
  let i = 0;
  res.spans.forEach((s, idx) => {
    if (s.start > i) parts.push(res.question.slice(i, s.start));
    parts.push(<mark key={idx} className={`hl hl-${s.key}${live.has(s.key) ? "" : " hl-off"}`}>{res.question.slice(s.start, s.end)}</mark>);
    i = s.end;
  });
  if (i < res.question.length) parts.push(res.question.slice(i));
  return <p className="question-echo">{parts}</p>;
}

function SqlView({ res }: { res: AskResponse }) {
  const [tab, setTab] = useState("postings");
  const [copied, setCopied] = useState(false);
  const text = res.sql[tab];
  let body: React.ReactNode = text;
  if (tab === "postings" && res.clauses.length) {
    const head = text.split("\nWHERE ")[0];
    const tail = text.slice(text.indexOf("\nORDER BY"));
    body = (<>{head}{"\nWHERE "}{res.clauses.map((c, i) => (<span key={i}>{i > 0 && "\n  AND "}<mark className={`hl hl-${c.key}`}>{c.sql}</mark></span>))}{tail}</>);
  }
  return (
    <div className="sql">
      <div className="sql-bar">
        <div className="tabs" role="tablist" aria-label="Queries behind this dashboard">
          {Object.keys(res.sql).map((nm) => (
            <button key={nm} role="tab" aria-selected={tab === nm} className={tab === nm ? "on" : ""} onClick={() => setTab(nm)}>{nm.replace(/_/g, " ")}</button>
          ))}
        </div>
        <button className="ghost" onClick={() => { navigator.clipboard?.writeText(text); setCopied(true); setTimeout(() => setCopied(false), 1500); }}>{copied ? "Copied" : "Copy SQL"}</button>
      </div>
      <pre><code>{body}</code></pre>
    </div>
  );
}

function LevelRanges({ rows, tip }: { rows: Row[]; tip: Tip }) {
  const sorted = LEVEL_ORDER.map((l) => rows.find((r) => r.experience_level === l)).filter((r) => r && r.median != null) as Row[];
  if (!sorted.length) return <p className="empty">No postings with pay here.</p>;
  const max = Math.max(...sorted.map((r) => n(r.p75))) * 1.08;
  return (
    <div className="ranges">
      {sorted.map((r) => {
        const l = (n(r.p25) / max) * 100, w = ((n(r.p75) - n(r.p25)) / max) * 100, m = (n(r.median) / max) * 100;
        return (
          <div className="range-row" key={String(r.experience_level)}
            {...tip.bind([String(r.experience_level), `${count(r.with_pay)} postings with pay (of ${count(r.postings)})`, `Median ${money(r.median)}`, `Middle 50%: ${money(r.p25)}–${money(r.p75)}`])}>
            <span className="rlabel">{String(r.experience_level).replace(" level", "")}<small>{count(r.with_pay)} with pay</small></span>
            <span className="track"><span className="band" style={{ left: `${l}%`, width: `${Math.max(w, 0.8)}%` }} /><span className="tick" style={{ left: `${m}%` }} /></span>
            <span className="rval">{money(r.median)}</span>
          </div>
        );
      })}
      <p className="axis-note">Bar = middle 50% of advertised yearly pay, line = median</p>
    </div>
  );
}

function Bars({ rows, label, value, right, tip, lines, onPick, fmtLabel }: {
  rows: Row[]; label: string; value: string; right: (r: Row) => string; tip: Tip; lines: (r: Row) => string[];
  onPick?: (r: Row) => void; fmtLabel?: (v: string) => string;
}) {
  const rs = rows.filter((r) => r[value] != null);
  if (!rs.length) return <p className="empty">Not enough postings with recorded applications.</p>;
  const max = Math.max(...rs.map((r) => n(r[value])));
  return (
    <ul className="bars">
      {rs.map((r, i) => (
        <li key={i} {...tip.bind(lines(r))} className={onPick ? "pickable" : ""} onClick={() => onPick?.(r)}>
          <span className="blabel">{fmtLabel ? fmtLabel(String(r[label])) : String(r[label])}</span>
          <span className="btrack"><span className="bar" style={{ width: `${(n(r[value]) / max) * 100}%` }} /></span>
          <span className="bval">{right(r)}</span>
        </li>
      ))}
    </ul>
  );
}

function Panel({ title, sub, children }: { title: string; sub?: string; children: React.ReactNode }) {
  return (<section className="panel"><header><h3>{title}</h3>{sub && <p>{sub}</p>}</header>{children}</section>);
}

export default function Dashboard({ run, aiEnabled = false }: Props) {
  const [q, setQ] = useState(EXAMPLES[0]);
  const [res, setRes] = useState<AskResponse | null>(null);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const [useAI, setUseAI] = useState(false);
  const [edited, setEdited] = useState(false);
  const [asOf, setAsOf] = useState<string>("");
  const tip = useTip();
  const reqId = useRef(0);
  const [demo, setDemo] = useState<{ present: boolean | null; busy: boolean; note: string }>({ present: null, busy: false, note: "" });

  // isEdit: filters changed by hand. refresh: same filters re-run (Refresh link, demo buttons), so nothing was edited.
  const go = useCallback(async (req: AskRequest & { useAI?: boolean }, isEdit = false, refresh = false) => {
    const id = ++reqId.current;
    setBusy(true); setErr(null);
    try {
      const r = await run(req);
      if (id !== reqId.current) return;
      if ((r as unknown as { error?: string }).error) throw new Error((r as unknown as { error: string }).error);
      if ((isEdit || refresh) && res) { r.spans = res.spans; r.question = res.question; r.unused = res.unused; }
      setRes(r); setEdited(refresh ? edited : isEdit); setAsOf(new Date().toLocaleTimeString());
    } catch (e) {
      if (id === reqId.current) setErr(e instanceof Error ? e.message : String(e));
    } finally {
      if (id === reqId.current) setBusy(false);
    }
  }, [run, res, edited]);

  useEffect(() => { go({ question: EXAMPLES[0] }); }, []); // eslint-disable-line react-hooks/exhaustive-deps

  useEffect(() => {
    fetch("/api/demo", { cache: "no-store" }).then((r) => r.json()).then((j) => setDemo((d) => ({ ...d, present: Boolean(j.present) }))).catch(() => {});
  }, []);

  // Adds or removes the one test posting in the database, then re-runs the current question so the change shows.
  const changeData = async (action: "add" | "remove") => {
    setDemo((d) => ({ ...d, busy: true, note: "" }));
    try {
      const r = await fetch("/api/demo", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ action }), cache: "no-store" });
      const j = await r.json();
      if (j.error) throw new Error(j.error);
      setDemo({ present: Boolean(j.present), busy: false,
        note: action === "add" ? "Added 1 test ad to the database: Data Analyst, Denver CO, mid-senior, $95k–$115k, 100 views, 10 applications."
                               : "Deleted the test ad from the database. Its pay row was deleted with it." });
      if (res) await go({ filters: res.filters }, false, true);
    } catch (e) {
      setDemo((d) => ({ ...d, busy: false, note: `Couldn't change the data: ${e instanceof Error ? e.message : String(e)}` }));
    }
  };

  const s = res?.data.summary?.[0] ?? {};
  const total = n(s.postings);
  const live = useMemo(() => new Set(res?.chips.map((c) => c.key) ?? []), [res]);
  const pickState = (r: Row) => r.state_code && res && go({ filters: { ...res.filters, states: [String(r.state_code)] } }, true);
  const engLines = (lab: string) => (r: Row) => [lab, `${rate(r.apps_per_100_views)} applications per 100 views`, `${count(r.engagement_postings)} postings with recorded applications`];

  return (
    <div className="page">
      <form className="ask" onSubmit={(e) => { e.preventDefault(); if (q.trim()) go({ question: q, useAI }); }}>
        <label htmlFor="q" className="sr">Your question</label>
        <textarea id="q" rows={2} value={q} onChange={(e) => setQ(e.target.value)}
          onKeyDown={(e) => { if (e.key === "Enter" && !e.shiftKey) { e.preventDefault(); if (q.trim()) go({ question: q, useAI }); } }}
          placeholder="e.g. entry level accountants in Illinois that list pay" />
        <div className="ask-row">
          <div className="examples">
            {EXAMPLES.map((ex) => (<button type="button" key={ex} className="example" onClick={() => { setQ(ex); go({ question: ex, useAI }); }}>{ex}</button>))}
          </div>
          <div className="ask-actions">
            {aiEnabled && <label className="toggle"><input type="checkbox" checked={useAI} onChange={(e) => setUseAI(e.target.checked)} /> Read with Claude</label>}
            <button className="primary" type="submit" disabled={busy}>{busy ? "Running…" : "Run question"}</button>
          </div>
        </div>
      </form>

      {err && <p className="error">Couldn&apos;t run that question: {err}</p>}

      {res && (
        <>
          <section className="translate" aria-live="polite">
            <div className="translate-left">
              <h2>What we understood</h2>
              {res.parser === "ai" ? <p className="question-echo">{res.question}</p> : <Highlighted res={res} live={live} />}
              <div className="chips">
                {res.chips.length === 0 && <span className="muted">No filters: showing every posting.</span>}
                {res.chips.map((c) => (
                  <span key={c.key + c.value} className={`chip hl-${c.key}`}>
                    <span className="chip-k">{c.label}</span> {c.value}
                    <button aria-label={`Remove ${c.label} filter`} onClick={() => go({ filters: clearKey(res.filters, c.key as FilterKey) }, true)}>×</button>
                  </span>
                ))}
              </div>
              {res.unused.length > 0 && !edited && <p className="unused">Not used: {res.unused.join(", ")}. {aiEnabled ? "Try “Read with Claude” or rephrase." : "Try rephrasing."}</p>}
              {edited && <p className="unused">Filters edited by hand. Struck-through phrases no longer apply.</p>}
              <p className="timing">
                {count(total)} postings, {Object.keys(res.sql).length} live queries in {res.ms} ms, as of {asOf}.{" "}
                <button className="linkish" onClick={() => go({ filters: res.filters }, false, true)} disabled={busy}>Refresh</button>
              </p>
              <div className="demo-bar">
                <span className="demo-label">Live data test</span>
                <button type="button" className="example" onClick={() => changeData("add")} disabled={demo.busy || busy || demo.present === true}>Add a test job ad</button>
                <button type="button" className="example" onClick={() => changeData("remove")} disabled={demo.busy || busy || demo.present === false}>Delete the test job ad</button>
                <span className="demo-state">{demo.busy ? "Writing to the database…" : demo.present ? "Test ad is in the database" : demo.present === false ? "No test ad in the database" : ""}</span>
                {demo.note && <p className="demo-note">{demo.note}</p>}
              </div>
            </div>
            <SqlView res={res} />
          </section>

          <section className="kpis">
            <div className="kpi"><span className="kv">{count(total)}</span><span className="kl">postings at {count(s.companies)} companies</span></div>
            <div className="kpi"><span className="kv">{money(s.median)}</span><span className="kl">median advertised pay ({count(s.with_pay)} postings, {pct(n(s.with_pay), total)} of matches)</span></div>
            <div className="kpi"><span className="kv">{money(s.p25)}–{money(s.p75)}</span><span className="kl">middle 50%: a defensible range to post</span></div>
            <div className="kpi"><span className="kv">{rate(s.apps_per_100_views)}</span><span className="kl">applications per 100 views ({count(s.engagement_postings)} postings record applications)</span></div>
          </section>

          <div className="grid">
            <Panel title="Pay benchmark by experience" sub="Advertised yearly pay, USD">
              <LevelRanges rows={res.data.by_level} tip={tip} />
            </Panel>
            <Panel title="Does listing pay change response?" sub="Applications per 100 views">
              <Bars rows={VIS_ORDER.map((v) => res.data.pay_visibility.find((r) => r.pay_visibility === v)).filter(Boolean) as Row[]}
                label="pay_visibility" value="apps_per_100_views" right={(r) => rate(r.apps_per_100_views)} tip={tip} lines={(r) => engLines(String(r.pay_visibility))(r)} />
            </Panel>
            <Panel title="How candidates apply" sub="Applications per 100 views">
              <Bars rows={res.data.application_type.filter((r) => r.application_type !== "UnknownApply")} label="application_type" value="apps_per_100_views"
                right={(r) => rate(r.apps_per_100_views)} tip={tip} fmtLabel={(v) => APPLICATION_LABEL[v] ?? v}
                lines={(r) => engLines(APPLICATION_LABEL[String(r.application_type)] ?? String(r.application_type))(r)} />
            </Panel>
            <Panel title="Response by job function" sub="Applications per 100 views, biggest functions">
              <Bars rows={res.data.by_function} label="function_name" value="apps_per_100_views" right={(r) => rate(r.apps_per_100_views)} tip={tip}
                lines={(r) => [...engLines(String(r.function_name))(r), `${count(r.postings)} postings in total`]} />
            </Panel>
            {res.filters.states.length === 1 ? (
              <Panel title="Top cities" sub="Postings, with median pay">
                <Bars rows={res.data.by_place} label="place" value="postings" right={(r) => money(r.median)} tip={tip} lines={(r) => [String(r.place), `${count(r.postings)} postings`, `Median pay ${money(r.median)}`]} />
              </Panel>
            ) : (
              <Panel title="Top states" sub="Click a state to narrow to it">
                <Bars rows={res.data.by_place} label="place" value="postings" right={(r) => money(r.median)} tip={tip} onPick={pickState} lines={(r) => [String(r.place), `${count(r.postings)} postings`, `Median pay ${money(r.median)}`]} />
              </Panel>
            )}
            <Panel title="Top hiring companies" sub="Postings, with median pay; (agency) = staffing firm">
              <Bars rows={res.data.top_companies.map((r) => ({ ...r, company_label: `${r.company_name ?? "Unknown employer"}${r.staffing_agency ? " (agency)" : ""}` }))}
                label="company_label" value="postings" right={(r) => money(r.median)} tip={tip} lines={(r) => [String(r.company_label), `${count(r.postings)} postings`, `Median pay ${money(r.median)}`]} />
            </Panel>
          </div>

          <section className="panel table-panel">
            <header><h3>Matching postings</h3><p>Top {Math.min(100, total)} of {count(total)}</p></header>
            <div className="table-scroll">
              <table>
                <thead><tr><th>Title</th><th>Company</th><th>Location</th><th>Experience</th><th className="num">Yearly pay</th><th>Pay source</th><th className="num">Views</th><th className="num">Applies</th></tr></thead>
                <tbody>
                  {res.data.postings.map((r) => (
                    <tr key={String(r.job_id)}>
                      <td>{r.job_posting_url ? <a href={String(r.job_posting_url)} target="_blank" rel="noreferrer">{String(r.title)}</a> : String(r.title)}</td>
                      <td>{String(r.company_name ?? "Unknown")}</td>
                      <td>{[r.city, r.state_code].filter(Boolean).join(", ") || "—"}{r.is_remote_flagged ? " (remote)" : ""}</td>
                      <td>{String(r.experience_level)}</td>
                      <td className="num">{r.annual_mid == null ? "—" : n(r.annual_min) && n(r.annual_max) && n(r.annual_min) !== n(r.annual_max) ? `${money(r.annual_min)}–${money(r.annual_max)}` : money(r.annual_mid)}</td>
                      <td><span className="src"><i className={`sw sw-${r.pay_source ?? "none"}`} />{r.pay_source === "pay_field" ? "Pay field" : r.pay_source === "description" ? "Description" : "None"}</span></td>
                      <td className="num">{r.views == null ? "—" : count(r.views)}</td>
                      <td className="num">{r.applies == null ? "—" : count(r.applies)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </section>
        </>
      )}
      {tip.node}
    </div>
  );
}
