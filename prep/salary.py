"""Stage 1 gap-filling: pull a pay range out of free-text job descriptions."""
import re

HOURS_PER_YEAR = 2080
MULT = {"hour": HOURS_PER_YEAR, "week": 52, "month": 12, "year": 1}

NUM = r"(\d{1,3}(?:,\d{3})+(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?)\s*([kK])?"
UNIT = (r"(?:\s*(?:/|per|an|a|each)\s*|\s+)?"
        r"(hour|hr|hourly|year|yr|annum|annually|annual|month|mo|monthly|week|wk|weekly)?")
RANGE_RX = re.compile(r"\$\s?" + NUM + r"\s*(?:usd)?\s*(?:-|–|—|to|and)\s*\$?\s?" + NUM + r"\s*(?:usd)?" + UNIT, re.I)
SINGLE_RX = re.compile(r"\$\s?" + NUM + r"\s*(?:usd)?" + UNIT, re.I)
CONTEXT_RX = re.compile(r"salary|pay|compensation|wage|rate|range|base|hourly|annual|earn|ote|income", re.I)
NOISE_RX = re.compile(r"million|billion|\bmm?\b|revenue|funding|raised|bonus|sign[- ]on|relocation|401|tuition|stipend|reimburse|valuation|budget|award|referral", re.I)


def _num(s, k):
    v = float(s.replace(",", ""))
    return v * 1000 if k else v


def _unit(u, lo):
    u = (u or "").lower()
    if u.startswith(("hour", "hr")):
        return "hour"
    if u.startswith(("week", "wk")):
        return "week"
    if u.startswith(("month", "mo")):
        return "month"
    if u.startswith(("year", "yr", "annu")):
        return "year"
    # no unit written: infer from magnitude
    if lo < 300:
        return "hour"
    if lo >= 15000:
        return "year"
    return None  # ambiguous (e.g. $3,000) -> skip


def _ok(annual_lo, annual_hi):
    return 15_000 <= annual_lo <= 900_000 and 15_000 <= annual_hi <= 1_200_000 and annual_hi >= annual_lo and annual_hi <= annual_lo * 4


def extract_salary(text):
    """Return (min_annual, max_annual, interval, snippet) or None."""
    if not text or "$" not in text:
        return None
    t = text.replace("\\", "")
    best = None
    for rx, is_range in ((RANGE_RX, True), (SINGLE_RX, False)):
        for m in rx.finditer(t):
            g = m.groups()
            lo = _num(g[0], g[1])
            hi = _num(g[2], g[3]) if is_range else lo
            unit = _unit(g[4] if is_range else g[2], lo)
            if unit is None:
                continue
            window = t[max(0, m.start() - 90): m.end() + 25]
            if NOISE_RX.search(t[max(0, m.start() - 40): m.end() + 15]):
                continue
            lo_a, hi_a = lo * MULT[unit], hi * MULT[unit]
            if not _ok(lo_a, hi_a):
                continue
            score = (2 if CONTEXT_RX.search(window) else 0) + (1 if is_range else 0)
            if best is None or score > best[0]:
                best = (score, round(lo_a), round(hi_a), {"hour": "hourly", "week": "weekly", "month": "monthly", "year": "yearly"}[unit],
                        m.group(0).strip()[:80])
            if score >= 3:
                break
        if best and best[0] >= 3:
            break
    if best is None or best[0] < 2:  # require pay-ish context nearby
        return None
    return best[1:]
