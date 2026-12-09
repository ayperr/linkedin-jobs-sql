"""Prepare the Kaggle LinkedIn files (arshkon/linkedin-job-postings) for loading into Supabase.

Supabase's free tier holds 500 MB, and postings.csv alone is 517 MB because of the
free-text descriptions. So this script:
  1. writes every table as-is EXCEPT the two long text columns (description, skills_desc),
     split into JSON chunks that Supabase pulls in with SQL (sql/02_load_raw.sql);
  2. reads the descriptions once, here, to find pay ranges written in the text
     (e.g. "$112,000 - $154,000"), and writes those findings as their own small table.
Everything else (cleaning, redesign, insights) happens in SQL inside Supabase.

usage: python prep/prepare.py <unzipped kaggle folder> <output data folder>
"""
import json, math, os, sys
from multiprocessing import Pool
import duckdb
from salary import extract_salary

SRC, OUT = sys.argv[1], sys.argv[2]
CHUNK_BYTES = 6_000_000
FILES = {
    "postings": "postings.csv", "salaries": "jobs/salaries.csv", "job_skills": "jobs/job_skills.csv",
    "job_industries": "jobs/job_industries.csv", "benefits": "jobs/benefits.csv", "industries": "mappings/industries.csv",
    "skills": "mappings/skills.csv", "employee_counts": "companies/employee_counts.csv",
    "company_specialities": "companies/company_specialities.csv", "companies": "companies/companies.csv",
    "company_industries": "companies/company_industries.csv",
}
con = duckdb.connect()


def clean(v):
    if isinstance(v, float):
        if math.isnan(v):
            return None
        if v.is_integer() and abs(v) < 2**53:
            return int(v)
    return v


def write_chunks(name, rows, cols):
    os.makedirs(f"{OUT}/{name}", exist_ok=True)
    chunk, size, n, files = [], 2, 0, []
    for r in rows:
        obj = {c: clean(v) for c, v in zip(cols, r)}
        s = json.dumps(obj, ensure_ascii=False, separators=(",", ":"))
        if size + len(s) > CHUNK_BYTES and chunk:
            files.append(flush(name, n, chunk)); n += 1; chunk, size = [], 2
        chunk.append(s); size += len(s) + 1
    if chunk:
        files.append(flush(name, n, chunk))
    return files


def flush(name, n, chunk):
    path = f"{name}/{n:02d}.json"
    with open(f"{OUT}/{path}", "w", encoding="utf-8") as f:
        f.write("[" + ",".join(chunk) + "]")
    return path


manifest = {}
for name, f in FILES.items():
    rel = con.sql(f"select * from read_csv('{SRC}/{f}', header=true, sample_size=-1)")
    cols = [c for c in rel.columns if c not in ("description", "skills_desc")]
    rows = con.sql(f"select {', '.join(chr(34)+c+chr(34) for c in cols)} from read_csv('{SRC}/{f}', header=true, sample_size=-1) order by 1").fetchall()
    manifest[name] = {"rows": len(rows), "files": write_chunks(name, rows, cols)}
    print(name, len(rows), len(manifest[name]["files"]), "files")

# ---- pay written in the description text ----------------------------------------------------
desc = con.sql(f"""select job_id, description, coalesce(max_salary, med_salary, min_salary) is not null as has_field
                   from read_csv('{SRC}/postings.csv', header=true, sample_size=-1) order by job_id""").fetchall()


def work(r):
    return r[0], r[2], extract_salary(r[1])


with Pool(os.cpu_count()) as p:
    res = p.map(work, desc, chunksize=2000)
rows = [(jid, has, s[0], s[1], s[2], s[3]) for jid, has, s in res if s]
cols = ["job_id", "has_pay_field", "annual_min", "annual_max", "pay_interval", "snippet"]
manifest["description_pay"] = {"rows": len(rows), "files": write_chunks("description_pay", rows, cols)}
print("description_pay", len(rows), "found;", sum(1 for r in rows if not r[1]), "in postings without a pay field")
json.dump(manifest, open(f"{OUT}/manifest.json", "w"), indent=1)
