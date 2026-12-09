// Turns a recruiter's plain-English question into structured filters.
// Rule-based on purpose: every filter traces back to the exact words that produced it,
// so the UI can highlight the phrase and the SQL clause it became.
import { INDUSTRY_ALIASES, LEVELS, Level, PLACE_ALIASES, ROLE_ALIASES, STATES } from "./vocab";

export type FilterKey =
  | "location" | "salary" | "level" | "role" | "remote" | "workType" | "industry" | "company"
  | "title" | "payListed" | "appType" | "staffing" | "sort";

export type Filters = {
  states: string[];
  salaryMin: number | null;
  salaryMax: number | null;
  levels: Level[];
  roles: string[];
  remote: boolean | null;
  workTypes: string[];
  industries: string[];
  companies: string[];
  titleTerms: string[];
  payListed: boolean | null;
  appTypes: string[];
  excludeStaffing: boolean;
  sort: "pay_desc" | "pay_asc" | "recent" | "engagement";
};

export type Span = { start: number; end: number; key: FilterKey; text: string };
export type Parsed = { filters: Filters; spans: Span[]; unused: string[] };

export const emptyFilters = (): Filters => ({
  states: [], salaryMin: null, salaryMax: null, levels: [], roles: [], remote: null, workTypes: [], industries: [],
  companies: [], titleTerms: [], payListed: null, appTypes: [], excludeStaffing: false, sort: "pay_desc",
});

const esc = (s: string) => s.replace(/[.*+?^${}()|[\]\\/]/g, "\\$&");
const word = (s: string, plural = false) =>
  new RegExp(`(?<![\\w+#./$])${esc(s)}${plural ? "(?:s|es)?" : ""}(?![\\w+#/])`, "gi");
const uniq = <T,>(a: T[]) => Array.from(new Set(a));

const NUM = String.raw`\$?\s?(\d{1,3}(?:,\d{3})+(?:\.\d+)?|\d+(?:\.\d+)?)\s?(k\b|m\b|thousand|grand)?`;
const HOURLY = String.raw`(\s*(?:\/\s*(?:hr|hour)|an hour|per hour|hourly|\/h\b))?`;

function money(n: string, suffix: string | undefined, hourly: boolean, forceK = false): number | null {
  let v = parseFloat(n.replace(/,/g, ""));
  if (Number.isNaN(v)) return null;
  const s = (suffix || "").toLowerCase();
  if (s === "k" || s === "thousand" || s === "grand" || forceK) v *= 1000;
  else if (s === "m") v *= 1_000_000;
  else if (hourly) v *= 2080;
  else if (v >= 15 && v < 1000) v *= 1000;
  return Math.round(v);
}

const STOP = new Set(
  ("show me find get list all any the a an of for in on at with and or to that are is which who jobs job positions " +
    "position roles role openings opening postings posting listings ads ad paying pay pays salary salaries range ranges " +
    "between from where located based level levels per year annually hour hourly please can you i we our companies " +
    "company industry sector what how many much + engineer engineers only state states compare by").split(" "),
);

export function parseQuestion(question: string): Parsed {
  const text = question;
  const low = question.toLowerCase();
  const taken = new Array(text.length).fill(false);
  const spans: Span[] = [];
  const f = emptyFilters();

  const free = (s: number, e: number) => { for (let i = s; i < e; i++) if (taken[i]) return false; return true; };
  const claim = (s: number, e: number, key: FilterKey) => {
    for (let i = s; i < e; i++) taken[i] = true;
    spans.push({ start: s, end: e, key, text: text.slice(s, e) });
  };
  const scan = (rx: RegExp, key: FilterKey, on: (m: RegExpExecArray) => boolean, src: string = low) => {
    rx.lastIndex = 0;
    let m: RegExpExecArray | null;
    while ((m = rx.exec(src))) {
      const s = m.index, e = m.index + m[0].length;
      if (m[0].length === 0) { rx.lastIndex++; continue; }
      if (free(s, e) && on(m)) claim(s, e, key);
    }
  };

  // quoted phrase -> title contains
  scan(/"([^"]{2,60})"/g, "title", (m) => { f.titleTerms.push(m[1].trim()); return true; }, text);

  // ---- pay ----------------------------------------------------------------------------
  scan(new RegExp(String.raw`(?:between|from)?\s*${NUM}\s*(?:-|–|—|to|and)\s*${NUM}${HOURLY}`, "g"), "salary", (m) => {
    const hourly = !!m[5];
    const looksMoney = /\$/.test(m[0]) || m[2] || m[4] || hourly || parseFloat(m[1].replace(/,/g, "")) >= 1000;
    if (!looksMoney) return false;
    const hi = money(m[3], m[4], hourly);
    const lo = money(m[1], m[2], hourly, !m[2] && !!m[4] && parseFloat(m[1]) < 1000);
    if (lo == null || hi == null || lo > hi) return false;
    f.salaryMin = lo; f.salaryMax = hi; return true;
  });
  scan(new RegExp(String.raw`(?:over|above|more than|at least|minimum(?: of)?|starting at|north of|>=?)\s*${NUM}${HOURLY}`, "g"), "salary", (m) => {
    const v = money(m[1], m[2], !!m[3]); if (v == null || v < 15000) return false; f.salaryMin = v; return true;
  });
  scan(new RegExp(String.raw`${NUM}${HOURLY}\s*(?:\+|or more|and up|plus|or higher)${HOURLY}`, "g"), "salary", (m) => {
    const v = money(m[1], m[2], !!(m[3] || m[4])); if (v == null || v < 15000) return false; f.salaryMin = v; return true;
  });
  scan(new RegExp(String.raw`(?:under|below|less than|at most|up to|max(?:imum)?(?: of)?|no more than|<=?)\s*${NUM}${HOURLY}`, "g"), "salary", (m) => {
    const v = money(m[1], m[2], !!m[3]); if (v == null || v < 15000) return false; f.salaryMax = v; return true;
  });

  // ---- pay listed / application type / staffing -----------------------------------------
  scan(/\b(?:no|without|hid(?:e|ing|es)|not (?:show|list)ing|don'?t (?:show|list))\s+(?:the\s+)?(?:pay|salar(?:y|ies))(?:\s+(?:listed|shown|ranges?))?\b|\bpay (?:is )?not (?:listed|shown|posted)\b/g,
    "payListed", () => { f.payListed = false; return true; });
  scan(/\b(?:with|that (?:show|list|post)s?|showing|listing|posting|disclos(?:e|ing))\s+(?:the\s+)?(?:pay|salar(?:y|ies)|pay ranges?)\b|\bpay (?:is )?(?:listed|shown|posted|disclosed)\b/g,
    "payListed", () => { f.payListed = true; return true; });
  scan(/\beasy apply\b|\bapply on linkedin\b|\bon[- ]?site apply\b/g, "appType", () => { f.appTypes.push("SimpleOnsiteApply", "ComplexOnsiteApply"); return true; });
  scan(/\b(?:apply|applications?)\s+(?:on|via|through)\s+(?:the\s+|their\s+)?(?:company|employer'?s?)\s+(?:web)?site\b|\boff[- ]?site\b|\bexternal (?:apply|applications?)\b|\bcompany website\b/g, "appType", () => { f.appTypes.push("OffsiteApply"); return true; });
  scan(/\b(?:no|exclude|excluding|without) (?:staffing|recruit(?:ing|ers?)) (?:agenc(?:y|ies)|firms?)?\b|\bdirect employers?\b/g,
    "staffing", () => { f.excludeStaffing = true; return true; });

  // ---- sort ------------------------------------------------------------------------------
  scan(/\b(?:highest|best|top)[- ]paying\b|\bhighest (?:pay|salar(?:y|ies))\b/g, "sort", () => { f.sort = "pay_desc"; return true; });
  scan(/\b(?:lowest|least)[- ]paying\b|\blowest (?:pay|salar(?:y|ies))\b/g, "sort", () => { f.sort = "pay_asc"; return true; });
  scan(/\b(?:newest|latest|most recent)\b/g, "sort", () => { f.sort = "recent"; return true; });
  scan(/\b(?:most|highest) (?:applications|applicants|engagement|response)\b/g, "sort", () => { f.sort = "engagement"; return true; });

  // ---- industry ---------------------------------------------------------------------------
  scan(/\b(?:in|at|within|for)\s+(?:the\s+)?([a-z&,\- ]{3,40}?)\s+(?:industry|sector|companies|firms|employers)\b/g, "industry", (m) => {
    const phrase = m[1].trim();
    const alias = INDUSTRY_ALIASES.find(([a]) => a === phrase);
    f.industries.push(alias ? alias[1] : phrase.replace(/\b\w/g, (c) => c.toUpperCase()));
    return true;
  });
  for (const [a, ind] of [...INDUSTRY_ALIASES].sort((x, y) => y[0].length - x[0].length))
    scan(new RegExp(`\\b(?:at|in)\\s+${esc(a)}\\b`, "g"), "industry", () => { f.industries.push(ind); return true; });

  // ---- location ---------------------------------------------------------------------------
  for (const [a, st] of [...PLACE_ALIASES].sort((x, y) => y[0].length - x[0].length))
    scan(word(a), "location", () => { f.states.push(st); return true; });
  for (const [code, name] of Object.entries(STATES).sort((x, y) => y[1].length - x[1].length))
    scan(word(name.toLowerCase()), "location", () => { f.states.push(code); return true; });
  scan(/\b([A-Z]{2})\b/g, "location", (m) => {
    if (!STATES[m[1]] || ["IN", "OR", "ME", "OK", "HI", "US", "AI", "ML", "QA", "HR", "UX", "PM", "VP", "IT", "BI", "RN"].includes(m[1])) return false;
    f.states.push(m[1]); return true;
  }, text);

  // ---- remote / work type ------------------------------------------------------------------
  scan(/\b(?:fully\s+)?remote\b|\bwork from home\b|\bwfh\b/g, "remote", () => { f.remote = true; return true; });
  scan(/\bon-?site\b(?! apply)|\bin[- ](?:office|person)\b|\bnot remote\b/g, "remote", () => { f.remote = false; return true; });
  const WT: [RegExp, string][] = [
    [/\bfull[- ]?time\b/g, "Full-time"], [/\bpart[- ]?time\b/g, "Part-time"],
    [/\bcontract(?:or|ors|s)?\b|\bfreelance\b/g, "Contract"], [/\btemp(?:orary)?\b/g, "Temporary"],
  ];
  for (const [rx, wt] of WT) scan(rx, "workType", () => { f.workTypes.push(wt); return true; });

  // ---- experience level (LinkedIn's labels) -------------------------------------------------
  const LV: [RegExp, Level[]][] = [
    [/\binterns?(?:hips?)?\b/g, ["Internship"]],
    [/\bentry[- ]level\b|\bentry\b|\bjunior\b|\bnew grads?\b|\bearly[- ]career\b|\bgraduates?\b/g, ["Entry level"]],
    [/\bassociate[- ]level\b|\bassociates?\b(?= (?:roles?|jobs?|positions?|level))/g, ["Associate"]],
    [/\bmid[- ]?(?:level|career|senior)?\b|\bsenior\b|\bsr\.?(?=\s)|\bexperienced\b|\blead\b|\bprincipal\b/g, ["Mid-Senior level"]],
    [/\bdirectors?\b|\bhead of\b/g, ["Director"]],
    [/\bexecutives?\b|\bvps?\b|\bvice presidents?\b|\bc-level\b/g, ["Executive"]],
  ];
  for (const [rx, lv] of LV) scan(rx, "level", () => { f.levels.push(...lv); return true; });

  // ---- roles -------------------------------------------------------------------------------
  for (const [a, roles] of [...ROLE_ALIASES].sort((x, y) => y[0].length - x[0].length))
    scan(word(a, true), "role", () => { f.roles.push(...roles); return true; });

  // ---- company: "at Google" --------------------------------------------------------------
  scan(/\bat\s+([A-Z][\w&.'\-]*(?:\s+[A-Z][\w&.'\-]*){0,3})/g, "company", (m) => {
    const name = m[1].trim();
    if (/^(Least|Most|The)$/.test(name)) return false;
    f.companies.push(name); return true;
  }, text);

  f.states = uniq(f.states);
  f.levels = uniq(f.levels).filter((l) => (LEVELS as readonly string[]).includes(l)) as Level[];
  f.roles = uniq(f.roles); f.workTypes = uniq(f.workTypes); f.industries = uniq(f.industries);
  f.companies = uniq(f.companies); f.titleTerms = uniq(f.titleTerms); f.appTypes = uniq(f.appTypes);

  const unused: string[] = [];
  const tokenRx = /[A-Za-z0-9+#.$/,'\-]+/g;
  let t: RegExpExecArray | null;
  while ((t = tokenRx.exec(text))) {
    const s = t.index, e = s + t[0].length;
    const w = t[0].toLowerCase().replace(/[.,?!]+$/, "");
    if (!free(s, e) || !w || STOP.has(w) || /^[\d$,.k\-]+$/.test(w)) continue;
    unused.push(t[0].replace(/[.,?!]+$/, ""));
  }
  spans.sort((a, b) => a.start - b.start);
  return { filters: f, spans, unused };
}

// ---- chips ----------------------------------------------------------------------------------
const k = (n: number) => (n >= 1000 ? `$${Math.round(n / 1000)}k` : `$${n}`);
export type Chip = { key: FilterKey; label: string; value: string };

export function describe(f: Filters): Chip[] {
  const chips: Chip[] = [];
  if (f.states.length) chips.push({ key: "location", label: "State", value: f.states.map((s) => STATES[s] ?? s).join(" or ") });
  if (f.salaryMin != null && f.salaryMax != null) chips.push({ key: "salary", label: "Pay", value: `${k(f.salaryMin)}–${k(f.salaryMax)}` });
  else if (f.salaryMin != null) chips.push({ key: "salary", label: "Pay", value: `${k(f.salaryMin)} or more` });
  else if (f.salaryMax != null) chips.push({ key: "salary", label: "Pay", value: `up to ${k(f.salaryMax)}` });
  if (f.levels.length) chips.push({ key: "level", label: "Experience", value: f.levels.join(" or ") });
  if (f.roles.length) chips.push({ key: "role", label: "Role", value: f.roles.join(" or ") });
  if (f.remote != null) chips.push({ key: "remote", label: "Remote", value: f.remote ? "Remote flagged" : "No remote flag" });
  if (f.workTypes.length) chips.push({ key: "workType", label: "Type", value: f.workTypes.join(" or ") });
  if (f.industries.length) chips.push({ key: "industry", label: "Industry", value: f.industries.join(" or ") });
  if (f.companies.length) chips.push({ key: "company", label: "Company", value: f.companies.join(" or ") });
  if (f.titleTerms.length) chips.push({ key: "title", label: "Title has", value: f.titleTerms.map((t) => `“${t}”`).join(" and ") });
  if (f.payListed != null) chips.push({ key: "payListed", label: "Pay", value: f.payListed ? "Listed in the ad" : "Not listed" });
  if (f.appTypes.length) chips.push({ key: "appType", label: "Apply via", value: f.appTypes.includes("OffsiteApply") ? "Company website" : "LinkedIn" });
  if (f.excludeStaffing) chips.push({ key: "staffing", label: "Employer", value: "No staffing agencies" });
  return chips;
}

export function clearKey(f: Filters, key: FilterKey): Filters {
  const g: Filters = JSON.parse(JSON.stringify(f));
  switch (key) {
    case "location": g.states = []; break;
    case "salary": g.salaryMin = null; g.salaryMax = null; break;
    case "level": g.levels = []; break;
    case "role": g.roles = []; break;
    case "remote": g.remote = null; break;
    case "workType": g.workTypes = []; break;
    case "industry": g.industries = []; break;
    case "company": g.companies = []; break;
    case "title": g.titleTerms = []; break;
    case "payListed": g.payListed = null; break;
    case "appType": g.appTypes = []; break;
    case "staffing": g.excludeStaffing = false; break;
    case "sort": g.sort = "pay_desc"; break;
  }
  return g;
}
