-- =====================================================================================
-- 04  Insights for Harbor Talent Partners (schema analytics)
-- Every view reads core.*, so the dashboards recalculate when postings are added or edited.
-- Engagement = 100 x SUM(applies) / SUM(views) over postings with a recorded application
-- count and at least one view ("engagement-eligible"). Pay = annualized midpoint of the
-- posted range, USD, $15k to $1M a year ("benchmark-eligible").
-- =====================================================================================

-- pay rule added after the first load: a range whose top is more than 4x its bottom is almost
-- always a typo (e.g. $100k-$1,220k), so it is kept but not used for benchmarks (idempotent)
update core.compensation
set is_benchmark_eligible = false, exclusion_reason = 'range wider than 4x (likely a typo)'
where is_benchmark_eligible and annual_min > 0 and annual_max > 4 * annual_min;

-- ---- one wide row per posting: the base every insight and the dashboard filter on ------------
create or replace view analytics.v_postings as
select p.job_id, p.title, p.role_family, p.experience_level, p.experience_level_source,
       p.state_code, s.state_name, p.city, p.work_type, p.is_remote_flagged, p.application_type,
       p.posted_by_staffing_agency, p.listed_at, p.views, p.applies,
       (p.applies is not null and p.views > 0) as engagement_eligible,
       p.company_id, co.name as company_name, co.size_band, sb.employees_label as company_size,
       emp.employee_count as employees_at_posting,
       c.source as pay_source, c.pay_period, c.annual_min, c.annual_mid, c.annual_max,
       coalesce(c.is_benchmark_eligible, false) as pay_eligible,
       case when c.source = 'pay_field' then 'Pay field'
            when c.source = 'description' then 'Pay in description only'
            else 'No pay listed' end as pay_visibility,
       coalesce(b.benefit_count, 0) as benefit_count,
       p.job_posting_url
from core.postings p
left join core.states s on s.state_code = p.state_code
left join core.companies co on co.company_id = p.company_id
left join core.company_size_bands sb on sb.size_band = co.size_band
left join core.compensation c on c.job_id = p.job_id
left join (select job_id, count(*) benefit_count from core.posting_benefits group by 1) b on b.job_id = p.job_id
left join lateral (
  select e.employee_count from core.company_employee_snapshots e
  where e.company_id = p.company_id and e.recorded_at <= p.listed_at
  order by e.recorded_at desc limit 1) emp on true;

-- ---- Insight 1: pay benchmarks (role x experience x state, with roll-ups) ---------------------
create or replace view analytics.pay_benchmarks as
select case when grouping(role_family) = 1 then 'All roles' else role_family end as role_family,
       case when grouping(experience_level) = 1 then 'All levels' else experience_level end as experience_level,
       case when grouping(state_code) = 1 then 'All states' else coalesce(state_code, 'Unknown') end as state_code,
       count(*) as postings,
       count(*) filter (where pay_eligible) as postings_with_pay,
       round(100.0 * count(*) filter (where pay_eligible) / count(*), 1) as pay_coverage_pct,
       percentile_cont(0.25) within group (order by annual_mid) filter (where pay_eligible)::int as pay_p25,
       percentile_cont(0.50) within group (order by annual_mid) filter (where pay_eligible)::int as pay_median,
       percentile_cont(0.75) within group (order by annual_mid) filter (where pay_eligible)::int as pay_p75
from analytics.v_postings
group by grouping sets ((role_family, experience_level, state_code), (role_family, experience_level), (role_family), ());

-- ---- Insight 2: does listing pay change applicant response? -------------------------------
-- Compared inside the same role family and experience level, so a mix of jobs can't fake an effect.
create or replace view analytics.pay_visibility_engagement as
with g as (
  select role_family, experience_level, (pay_visibility <> 'No pay listed') as pay_listed,
         count(*) n, sum(applies) applies, sum(views) views
  from analytics.v_postings where engagement_eligible
  group by 1, 2, 3
)
select a.role_family, a.experience_level,
       a.n as postings_with_pay, b.n as postings_without_pay,
       round(100.0 * a.applies / a.views, 1) as apps_per_100_views_with_pay,
       round(100.0 * b.applies / b.views, 1) as apps_per_100_views_without_pay
from g a join g b on a.role_family = b.role_family and a.experience_level = b.experience_level
where a.pay_listed and not b.pay_listed and a.n >= 30 and b.n >= 30;

create or replace view analytics.pay_visibility_summary as
select pay_visibility, application_type,
       count(*) filter (where engagement_eligible) as engagement_postings,
       round(100.0 * sum(applies) filter (where engagement_eligible) / nullif(sum(views) filter (where engagement_eligible), 0), 1) as apps_per_100_views
from analytics.v_postings
group by grouping sets ((pay_visibility), (application_type), (pay_visibility, application_type));

-- ---- Insight 3: where applicant response is weak (job function and industry) ----------------
create or replace view analytics.engagement_by_function as
select f.function_name,
       count(*) as postings,
       count(*) filter (where v.engagement_eligible) as engagement_postings,
       round(100.0 * count(*) filter (where v.engagement_eligible) / count(*), 1) as metric_coverage_pct,
       sum(v.views) filter (where v.engagement_eligible) as views,
       round(100.0 * sum(v.applies) filter (where v.engagement_eligible) / nullif(sum(v.views) filter (where v.engagement_eligible), 0), 1) as apps_per_100_views
from analytics.v_postings v
join core.posting_functions pf on pf.job_id = v.job_id
join core.job_functions f on f.function_code = pf.function_code
group by 1;

create or replace view analytics.engagement_by_industry as
select i.industry_name,
       count(*) as postings,
       count(*) filter (where v.engagement_eligible) as engagement_postings,
       round(100.0 * count(*) filter (where v.engagement_eligible) / count(*), 1) as metric_coverage_pct,
       sum(v.views) filter (where v.engagement_eligible) as views,
       round(100.0 * sum(v.applies) filter (where v.engagement_eligible) / nullif(sum(v.views) filter (where v.engagement_eligible), 0), 1) as apps_per_100_views
from analytics.v_postings v
join core.posting_industries pi on pi.job_id = v.job_id
join core.industries i on i.industry_id = pi.industry_id
group by 1;

-- ---- Secondary: remote flag, benefits, company size, staffing agencies, state pay coverage -----
create or replace view analytics.remote_effect as
select role_family, experience_level, is_remote_flagged,
       count(*) as postings,
       percentile_cont(0.5) within group (order by annual_mid) filter (where pay_eligible)::int as pay_median,
       round(100.0 * sum(applies) filter (where engagement_eligible) / nullif(sum(views) filter (where engagement_eligible), 0), 1) as apps_per_100_views
from analytics.v_postings
group by grouping sets ((is_remote_flagged), (role_family, experience_level, is_remote_flagged));

create or replace view analytics.benefits_vs_pay as
select role_family,
       case when benefit_count = 0 then '0' when benefit_count <= 2 then '1–2' when benefit_count <= 4 then '3–4' else '5+' end as benefits_listed,
       count(*) filter (where pay_eligible) as postings_with_pay,
       percentile_cont(0.5) within group (order by annual_mid) filter (where pay_eligible)::int as pay_median
from analytics.v_postings
group by grouping sets ((2), (1, 2));

create or replace view analytics.company_size_effect as
select coalesce(company_size, 'Unknown') as company_size, size_band,
       count(*) as postings,
       percentile_cont(0.5) within group (order by annual_mid) filter (where pay_eligible)::int as pay_median,
       round(100.0 * sum(applies) filter (where engagement_eligible) / nullif(sum(views) filter (where engagement_eligible), 0), 1) as apps_per_100_views
from analytics.v_postings
group by 1, 2;

-- states that required pay ranges in job postings by April 2024 (Colorado 2021; California,
-- Washington Jan 2023; New York Sept 2023)
create or replace view analytics.pay_coverage_by_state as
select state_code, state_name,
       state_code in ('CO','CA','WA','NY') as pay_range_law_in_2024,
       count(*) as postings,
       round(100.0 * count(*) filter (where pay_source is not null) / count(*), 1) as pct_with_pay,
       round(100.0 * count(*) filter (where pay_source = 'pay_field') / count(*), 1) as pct_pay_field
from analytics.v_postings
where state_code is not null
group by 1, 2, 3;

-- ---- "Same question, two engines": top 3 job functions per industry ---------------------------
-- (the MongoDB version of this query is in sql/mongo_comparison.js)
create or replace view analytics.top_functions_per_industry as
with counts as (
  select i.industry_name, f.function_name, count(distinct pf.job_id) as postings
  from core.posting_industries pi
  join core.industries i on i.industry_id = pi.industry_id
  join core.posting_functions pf on pf.job_id = pi.job_id
  join core.job_functions f on f.function_code = pf.function_code
  group by 1, 2
), ranked as (
  select *, row_number() over (partition by industry_name order by postings desc, function_name) as rank
  from counts
)
select industry_name, rank, function_name, postings from ranked where rank <= 3;

-- quick look
select * from analytics.pay_visibility_summary where application_type is null order by 1;
