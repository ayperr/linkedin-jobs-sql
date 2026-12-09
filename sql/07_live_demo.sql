-- =====================================================================================
-- 07  Live demo: prove the dashboard works when the data changes
-- 1. Open the market dashboard, filter Role = Data & BI Analysis, State = CO. Note the numbers.
-- 2. Run PART A here. Refresh the dashboard: +1 posting, +1 with pay, engagement recalculated.
-- 3. Switch the dashboard to another state: the test posting is excluded.
-- 4. Run PART B to remove it. Refresh: numbers back to where they started.
-- =====================================================================================

-- PART A: insert one test posting (100 views, 10 applications, $95k–$115k yearly)
insert into core.postings (job_id, company_id, title, role_family, location, city, state_code, work_type,
  experience_level, experience_level_source, is_remote_flagged, application_type, posted_by_staffing_agency,
  listed_at, views, applies)
values (999000000001, null, 'Data Analyst (DEMO TEST POSTING)', 'Data & BI Analysis', 'Denver, CO', 'Denver', 'CO',
  'Full-time', 'Mid-Senior level', 'linkedin', false, 'SimpleOnsiteApply', false, now(), 100, 10);

insert into core.compensation (job_id, source, pay_period, min_amount, max_amount, annual_min, annual_mid, annual_max,
  is_benchmark_eligible)
values (999000000001, 'pay_field', 'YEARLY', 95000, 115000, 95000, 105000, 115000, true);

select role_family, state_code, postings, postings_with_pay, pay_median
from analytics.pay_benchmarks
where role_family = 'Data & BI Analysis' and experience_level = 'Mid-Senior level' and state_code = 'CO';

-- PART B: remove the test posting (its compensation row goes with it: on delete cascade)
-- delete from core.postings where job_id = 999000000001;
