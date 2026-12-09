# Where we are (paused Tue Dec 8, 2026, 7:57 pm ET)

## Done, live in Supabase "SQL Project" (ref ytifofodsixedpmscvlz)
1. Diagnose — `00_setup_and_raw.sql`, `01_load_raw.sql`: all 11 Kaggle tables in `linkedin_raw`, counts verified.
   `03_diagnosis.sql`: `analytics.data_quality_scorecard` (18 measured problems).
2. Redesign — `02a`, `02b`, `02c`: `core` schema (one compensation table, 14,528 salaries recovered from
   description text, industry IDs, employee snapshots, staffing flag, PKs/FKs/CHECKs, indexes). Audit OK.
3. PostgreSQL on Supabase — chosen; argument + Mongo comparison still to write into slides (`analytics.top_functions_per_industry`).
4. Insights — `04_insights.sql`: pay benchmarks, pay visibility vs engagement, engagement by function/industry,
   remote, benefits, company size, pay coverage by state.

## In progress
5. Extend the model
   - `05_market_2026.sql`: was loading the 2026 snapshot in 3 parts when paused; the first part may have
     half-run. Next: check `market_2026.stage`, re-run `05_market_2026.sql` from the top (it drops and
     recreates the stage table), then `05b_market_compare.sql`.
   - TODO: hiring-outcomes extension (requisitions, applications, stage events, spend, engagement snapshots,
     structured skills) with clearly labelled sample data + extended ERD.

## To do
6. Two dashboards: market dashboard (live on `analytics.*`, demo: insert a test posting, refresh, delete)
   and hiring dashboard (sample data). New Vercel app on the user's own account, connected to this Supabase project.
7. Recommendations; rebuild the Claude Slides deck around the 7-step approach (Harbor Talent Partners).

Key findings so far: listing pay doesn't change applications per view within comparable roles (18.4 vs 18.8);
off-LinkedIn applications draw ~14 per 100 views vs ~21 on LinkedIn; remote-flagged ads draw far more response;
states that added pay-range laws in 2024–25 went from 36% to 61% of postings showing pay (no-law states 34% → 37%).
