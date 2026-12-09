# Harbor Talent Partners: LinkedIn job postings, SQL project

Fictional client brief: **Harbor Talent Partners**, a recruiting firm, needs a repeatable way to tell hiring teams
**what pay range to post** and **which job ads to review first** when applicant response is weak.

Data: [LinkedIn Job Postings 2023–24](https://www.kaggle.com/datasets/arshkon/linkedin-job-postings) (Arsh Koneru, CC BY-SA 4.0)
plus a spring-2026 snapshot (Zenodo record 20321172, CC BY 4.0), in PostgreSQL on Supabase.

## Run order (Supabase SQL editor)

| Step | File | What it does |
|---|---|---|
| 1 Diagnose | `sql/00_setup_and_raw.sql`, `sql/01_load_raw.sql` | 11 raw tables in `linkedin_raw`, loaded from `data/` |
| | `sql/03_diagnosis.sql` | `analytics.data_quality_scorecard`: 18 measured problems |
| 2 Redesign | `sql/02a…`, `02b…`, `02c…` | redesigned model in `core` (constraints, one compensation table, industry IDs) |
| 4 Insights | `sql/04_insights.sql` | `analytics.*` views: pay benchmarks, pay visibility vs response, function/industry, remote, benefits, size |
| 5 Extend | `sql/05_market_2026.sql`, `sql/05b_market_compare.sql` | 2026 snapshot and 2024 vs 2026 comparison |
| | `sql/06_hiring_extension.sql` | hiring-outcome tables (`hiring`) with **sample** data and KPI views |
| 6 Demo | `sql/07_live_demo.sql` | insert/remove a test posting to show the dashboard update |
| | `sql/mongo_comparison.js` | the same query as a MongoDB aggregation |

## Dashboards (Next.js, deploy on Vercel)

`/` market dashboard (live, plain-English question → SQL), `/hiring` hiring outcomes (sample data), `/data` data quality.
Set `DATABASE_URL` (Supabase → Connect → Transaction pooler) in Vercel. Optional `ANTHROPIC_API_KEY` enables "Read with Claude".

`prep/prepare.py` split the Kaggle files into `data/` and read pay ranges out of the descriptions (which are too large for Supabase's free tier).
