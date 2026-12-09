-- =====================================================================================
-- 05b  Classify 2026 titles with the same rules, then compare 2024 vs 2026
-- =====================================================================================

-- same title -> role family rules as core.postings, applied once per distinct title
create temp table title_role_map_2026 as
select t.title, coalesce(x.role_family, 'Other') as role_family
from (select distinct title from market_2026.stage) t
left join lateral (select r.role_family from core.role_family_rules r
                   where t.title ~* r.pattern order by r.priority limit 1) x on true;

truncate market_2026.postings;
insert into market_2026.postings
select s.job_id, s.title, st.state_code, s.experience_level, s.is_remote, s.work_type, s.first_seen, s.metro,
       s.pay_source, s.annual_mid, m.role_family
from market_2026.stage s
left join core.states st on st.state_code = s.state_code
join title_role_map_2026 m on m.title = s.title;
drop table market_2026.stage;

create index if not exists postings_2026_role on market_2026.postings (role_family);
create index if not exists postings_2026_state on market_2026.postings (state_code);

-- share of postings with real pay, by state, 2024 vs 2026
create or replace view analytics.pay_disclosure_2024_vs_2026 as
with y24 as (
  select state_code, count(*) n, 100.0 * count(*) filter (where pay_source is not null) / count(*) pct
  from analytics.v_postings where state_code is not null group by 1
), y26 as (
  select state_code, count(*) n, 100.0 * count(*) filter (where pay_source is not null) / count(*) pct
  from market_2026.postings where state_code is not null group by 1
)
select s.state_code, s.state_name,
       y24.n as postings_2024, round(y24.pct, 1) as pct_with_pay_2024,
       y26.n as postings_2026, round(y26.pct, 1) as pct_with_pay_2026,
       round(y26.pct - y24.pct, 1) as change_pts,
       case when s.state_code in ('CO','CA','WA','NY') then 'Law before 2024'
            when s.state_code in ('IL','MN','MD','MA','NJ','DC','HI','VT') then 'Law added 2024-2025'
            else 'No statewide law by April 2026' end as pay_range_law
from core.states s join y24 using (state_code) join y26 using (state_code)
where y24.n >= 1000 and y26.n >= 1000;

-- median real pay by role family and experience level, 2024 vs 2026 (comparable roles only)
create or replace view analytics.pay_2024_vs_2026 as
with y24 as (
  select role_family, experience_level, count(*) n,
         percentile_cont(0.5) within group (order by annual_mid)::int med
  from analytics.v_postings where pay_eligible group by 1, 2
), y26 as (
  select role_family, experience_level, count(*) n,
         percentile_cont(0.5) within group (order by annual_mid)::int med
  from market_2026.postings where annual_mid between 15000 and 1000000 group by 1, 2
)
select role_family, experience_level, y24.n as postings_2024, y24.med as median_pay_2024,
       y26.n as postings_2026, y26.med as median_pay_2026,
       round(100.0 * (y26.med - y24.med) / y24.med, 1) as change_pct
from y24 join y26 using (role_family, experience_level)
where y24.n >= 50 and y26.n >= 50;

select pay_range_law, count(*) states, round(avg(pct_with_pay_2024), 1) avg_2024, round(avg(pct_with_pay_2026), 1) avg_2026
from analytics.pay_disclosure_2024_vs_2026 group by 1 order by 1;
