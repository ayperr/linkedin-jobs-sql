# Project status (Dec 8, 2026)

All seven steps are done. Everything below is live.

| Piece | Where |
|---|---|
| Database | Supabase project "SQL Project" (ref `ytifofodsixedpmscvlz`), PostgreSQL, about 304 MB |
| SQL, data, app code | this repo, `ayperr/linkedin-jobs-sql` |
| Dashboards | Vercel project `harbor-talent-dashboards` (env var `DATABASE_URL` = Supabase transaction pooler, port 6543) |
| Slides | Claude Slides deck "Harbor Talent Partners: pricing jobs and fixing weak job ads" (23 slides) |

## The seven steps and the files that do them
1. **Diagnose**: `sql/00_setup_and_raw.sql`, `sql/01_load_raw.sql` (11 Kaggle tables in `linkedin_raw`, row counts verified);
   `sql/03_diagnosis.sql` (`analytics.data_quality_scorecard`, 18 measured problems).
2. **Redesign**: `sql/02a`–`02c` (`core` schema: one compensation table, 14,528 salaries read from description text,
   industry IDs, employee snapshots, staffing flag, PKs, FKs, CHECKs, indexes, load audit).
3. **PostgreSQL on Supabase**: argument in the deck; `sql/mongo_comparison.js` gives the same question as a Mongo pipeline.
4. **Insights**: `sql/04_insights.sql` (pay benchmarks, pay visibility vs response, function, industry, remote,
   company size, benefits, state pay coverage, top functions per industry).
5. **Extend the model**: `sql/05_market_2026.sql` + `05b_market_compare.sql` (311,270 spring-2026 postings, 2024 vs 2026 views);
   `sql/06_hiring_extension.sql` (schema `hiring`, clearly labelled sample data, `is_sample = true`).
6. **Dashboards**: Next.js app in `app/`, `components/`, `lib/`. Pages: `/` market (live data, plain-English questions
   become parameterized SQL), `/hiring` (sample data), `/data` (scorecard, load audit, 2024 vs 2026).
   Live demo: `sql/07_live_demo.sql` PART A inserts a test posting, PART B deletes it.
7. **Recommendations**: last slides of the deck.

## Before presenting
- Fill in team names and course on the cover and closing slides.
- Run the demo once: ask "mid-senior data analyst jobs in Colorado", run PART A, refresh, run PART B, refresh.
