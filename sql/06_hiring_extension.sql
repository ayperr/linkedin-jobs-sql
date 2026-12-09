-- =====================================================================================
-- 06  Step 5 (part 2): extend the model for hiring outcomes  (schema hiring)
-- LinkedIn postings show views and applications, not whether anyone was hired. These tables are
-- the data we recommend Harbor Talent Partners collect from its applicant-tracking system (ATS):
--   requisitions          the opening a posting is for (opened, filled, target pay)
--   applications          each applicant, with channel and a qualification score (job-specific rubric)
--   stage_events          dated steps: screen, interview, offer, hired, rejected, withdrew
--   posting_spend         money spent promoting each posting, by channel
--   engagement_snapshots  daily views and applications, so response can be tracked over time
--   skills, posting_skills  structured skills (the Kaggle "skills" are 35 broad job functions)
--
-- !! ALL ROWS BELOW ARE SAMPLE DATA, generated to demonstrate the dashboard. Every table has
-- !! is_sample = true. Replace with real ATS exports before drawing conclusions.
-- =====================================================================================

drop schema if exists hiring cascade;
create schema hiring;
comment on schema hiring is 'Hiring-outcome extension. Current rows are SAMPLE data (is_sample = true).';

create table hiring.requisitions (
  requisition_id   serial primary key,
  job_id           bigint unique references core.postings on delete set null,  -- the LinkedIn ad for this opening
  role_family      text not null,
  state_code       char(2) references core.states,
  opened_at        date not null,
  target_pay_min   integer,
  target_pay_max   integer,
  status           text not null check (status in ('open','filled','cancelled')),
  is_sample        boolean not null default true,
  check (target_pay_min is null or target_pay_max is null or target_pay_min <= target_pay_max)
);

create table hiring.applications (
  application_id   serial primary key,
  requisition_id   integer not null references hiring.requisitions on delete cascade,
  applied_at       date not null,
  channel          text not null check (channel in ('LinkedIn Easy Apply','Company careers site','Referral','Agency')),
  rubric_score     smallint not null check (rubric_score between 1 and 5),
  is_qualified     boolean generated always as (rubric_score >= 4) stored,  -- rubric: 4+ = meets must-haves
  is_sample        boolean not null default true
);

create table hiring.stage_events (
  application_id   integer references hiring.applications on delete cascade,
  stage            text not null check (stage in ('screen','interview','offer','hired','rejected','withdrew')),
  occurred_at      date not null,
  is_sample        boolean not null default true,
  primary key (application_id, stage)
);

create table hiring.posting_spend (
  job_id           bigint references core.postings on delete cascade,
  channel          text not null check (channel in ('LinkedIn promoted','Job boards','Agency fee')),
  amount_usd       numeric(10,2) not null check (amount_usd >= 0),
  is_sample        boolean not null default true,
  primary key (job_id, channel)
);

create table hiring.engagement_snapshots (
  job_id           bigint references core.postings on delete cascade,
  snapshot_date    date not null,
  views            integer not null check (views >= 0),
  applies          integer not null check (applies >= 0),
  is_sample        boolean not null default true,
  primary key (job_id, snapshot_date)
);

create table hiring.skills (skill_id serial primary key, name text not null unique);
create table hiring.posting_skills (
  job_id   bigint references core.postings on delete cascade,
  skill_id integer references hiring.skills,
  is_sample boolean not null default true,
  primary key (job_id, skill_id)
);

alter table hiring.requisitions enable row level security;
alter table hiring.applications enable row level security;
alter table hiring.stage_events enable row level security;
alter table hiring.posting_spend enable row level security;
alter table hiring.engagement_snapshots enable row level security;
alter table hiring.skills enable row level security;
alter table hiring.posting_skills enable row level security;

-- ---- SAMPLE DATA ----------------------------------------------------------------------------
select setseed(0.42);

-- 600 openings tied to real postings in 6 role families and 6 states
insert into hiring.requisitions (job_id, role_family, state_code, opened_at, target_pay_min, target_pay_max, status)
select p.job_id, p.role_family, p.state_code,
       (p.listed_at - (random() * 10)::int * interval '1 day')::date,
       c.annual_min::int, c.annual_max::int,
       case when random() < 0.78 then 'filled' when random() < 0.6 then 'open' else 'cancelled' end
from (
  select *, row_number() over (partition by role_family order by md5(job_id::text)) rn
  from core.postings
  where role_family in ('Software Engineering','Nursing','Data & BI Analysis','Sales & Business Development',
                        'Finance & Accounting','Marketing & Communications')
    and state_code in ('CA','NY','TX','FL','IL','WA')
) p
left join core.compensation c on c.job_id = p.job_id and c.is_benchmark_eligible
where p.rn <= 100;

-- applicants: more for postings that show pay and use LinkedIn's own apply flow (sample assumption)
insert into hiring.applications (requisition_id, applied_at, channel, rubric_score)
select r.requisition_id,
       r.opened_at + (random() * 25)::int,
       case when x < 0.48 then 'LinkedIn Easy Apply' when x < 0.78 then 'Company careers site'
            when x < 0.90 then 'Referral' else 'Agency' end,
       least(5, greatest(1, round(1.6 + random() * 2.6 + case when x >= 0.78 and x < 0.90 then 0.9 else 0 end
                              - case when x < 0.48 then 0.4 else 0 end)))::smallint
from hiring.requisitions r
cross join lateral generate_series(1, 12 + (random() * 40)::int
                                       + case when r.target_pay_min is not null then 10 else 0 end) g
cross join lateral (select random() + g * 0 as x) rx;

-- stages: qualified applicants are screened; a share are interviewed, offered and hired
insert into hiring.stage_events (application_id, stage, occurred_at)
select a.application_id, 'screen', a.applied_at + 3 + (random() * 4)::int
from hiring.applications a where a.is_qualified or random() < 0.15;

insert into hiring.stage_events (application_id, stage, occurred_at)
select s.application_id, 'interview',
       s.occurred_at + 5 + (random() * 10)::int
       + case r.role_family when 'Software Engineering' then 14 when 'Data & BI Analysis' then 8
                            when 'Nursing' then -4 when 'Sales & Business Development' then 0 else 4 end
from hiring.stage_events s join hiring.applications a using (application_id)
join hiring.requisitions r using (requisition_id)
where s.stage = 'screen' and random() < case when a.is_qualified then 0.45 else 0.08 end;

-- one hire per filled requisition: the first interviewed applicant gets the offer
insert into hiring.stage_events (application_id, stage, occurred_at)
select distinct on (a.requisition_id) s.application_id, 'offer', s.occurred_at + 4 + (random() * 9)::int
from hiring.stage_events s join hiring.applications a using (application_id)
join hiring.requisitions r using (requisition_id)
where s.stage = 'interview' and r.status = 'filled'
order by a.requisition_id, a.rubric_score desc, s.occurred_at;

insert into hiring.stage_events (application_id, stage, occurred_at)
select application_id, 'hired', occurred_at + 2 + (random() * 8)::int
from hiring.stage_events where stage = 'offer';

-- everyone not hired at a closed requisition is rejected or withdrew
insert into hiring.stage_events (application_id, stage, occurred_at)
select a.application_id, case when random() < 0.85 then 'rejected' else 'withdrew' end, a.applied_at + 20
from hiring.applications a join hiring.requisitions r using (requisition_id)
where r.status <> 'open'
  and not exists (select 1 from hiring.stage_events e where e.application_id = a.application_id and e.stage = 'hired');

-- promotion spend per posting
insert into hiring.posting_spend (job_id, channel, amount_usd)
select r.job_id, ch, round((case ch when 'LinkedIn promoted' then 150 + random() * 650
                                    when 'Job boards' then 80 + random() * 300
                                    else 1500 + random() * 4000 end)::numeric, 2)
from hiring.requisitions r
cross join unnest(array['LinkedIn promoted','Job boards','Agency fee']) ch
where r.job_id is not null and (ch <> 'Agency fee' or random() < 0.2);

-- 30 days of engagement per posting, ending at the posting's recorded totals where they exist
insert into hiring.engagement_snapshots (job_id, snapshot_date, views, applies)
select r.job_id, r.opened_at + d,
       (coalesce(p.views, 200) * (1 - exp(-d / 6.0)))::int,
       (coalesce(p.applies, coalesce(p.views, 200) / 6) * (1 - exp(-d / 8.0)))::int
from hiring.requisitions r join core.postings p using (job_id)
cross join generate_series(1, 30) d;

-- structured skills for the sample postings
insert into hiring.skills (name) values
 ('SQL'),('Python'),('Excel'),('Tableau'),('Salesforce'),('Java'),('React'),('AWS'),('Patient care'),('BLS'),
 ('Epic EHR'),('Financial modeling'),('GAAP'),('SEO'),('Google Analytics'),('CRM'),('Negotiation'),('Power BI');
insert into hiring.posting_skills (job_id, skill_id)
select distinct r.job_id, s.skill_id
from hiring.requisitions r
join hiring.skills s on s.name = any (case r.role_family
    when 'Software Engineering' then array['Python','Java','React','AWS','SQL']
    when 'Nursing' then array['Patient care','BLS','Epic EHR']
    when 'Data & BI Analysis' then array['SQL','Python','Excel','Tableau','Power BI']
    when 'Sales & Business Development' then array['Salesforce','CRM','Negotiation']
    when 'Finance & Accounting' then array['Excel','Financial modeling','GAAP']
    else array['SEO','Google Analytics','Excel'] end)
where r.job_id is not null and random() < 0.7;

-- ---- hiring KPIs (views the hiring dashboard reads) -------------------------------------------
create or replace view analytics.hiring_funnel as
select r.role_family,
       count(distinct r.requisition_id) as requisitions,
       count(a.application_id) as applications,
       count(a.application_id) filter (where a.is_qualified) as qualified,
       count(distinct e.application_id) filter (where e.stage = 'interview') as interviews,
       count(distinct e.application_id) filter (where e.stage = 'offer') as offers,
       count(distinct e.application_id) filter (where e.stage = 'hired') as hires,
       true as is_sample
from hiring.requisitions r
left join hiring.applications a using (requisition_id)
left join hiring.stage_events e using (application_id)
group by 1;

create or replace view analytics.hiring_time_to_fill as
select r.role_family, r.state_code,
       count(*) as filled,
       percentile_cont(0.5) within group (order by e.occurred_at - r.opened_at)::int as median_days_to_fill,
       true as is_sample
from hiring.requisitions r
join hiring.applications a using (requisition_id)
join hiring.stage_events e on e.application_id = a.application_id and e.stage = 'hired'
group by grouping sets ((r.role_family), (r.role_family, r.state_code));

create or replace view analytics.hiring_cost_per_qualified as
with spend as (select job_id, sum(amount_usd) spend from hiring.posting_spend group by 1),
q as (select requisition_id, count(*) filter (where is_qualified) qualified, count(*) apps from hiring.applications group by 1)
select r.role_family,
       (r.target_pay_min is not null) as pay_listed,
       count(*) as requisitions,
       sum(s.spend) as spend_usd,
       sum(q.qualified) as qualified_applicants,
       round(sum(s.spend) / nullif(sum(q.qualified), 0), 2) as cost_per_qualified,
       round(100.0 * sum(q.qualified) / nullif(sum(q.apps), 0), 1) as qualified_rate_pct,
       true as is_sample
from hiring.requisitions r join spend s using (job_id) join q using (requisition_id)
group by grouping sets ((r.role_family), (r.role_family, 2), (2));

create or replace view analytics.hiring_channel_quality as
select channel, count(*) as applications,
       round(100.0 * avg(is_qualified::int), 1) as qualified_rate_pct,
       count(*) filter (where exists (select 1 from hiring.stage_events e where e.application_id = a.application_id and e.stage = 'hired')) as hires,
       true as is_sample
from hiring.applications a group by 1;

select 'requisitions' t, count(*) from hiring.requisitions
union all select 'applications', count(*) from hiring.applications
union all select 'stage events', count(*) from hiring.stage_events
union all select 'hires', count(*) from hiring.stage_events where stage = 'hired';
