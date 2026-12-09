-- =====================================================================================
-- 02c  Compensation, posting links, indexes, load audit
-- (part of the redesigned model; run 02a, 02b, 02c in order)
-- =====================================================================================

-- ---- compensation: one row per posting that states pay ------------------------------------
create table core.compensation (
  job_id                bigint primary key references core.postings on delete cascade,
  source                text not null check (source in ('pay_field','description')),
  pay_period            text check (pay_period in ('HOURLY','WEEKLY','BIWEEKLY','MONTHLY','YEARLY')),
  currency              text not null default 'USD',
  compensation_type     text,
  min_amount            numeric,     -- as posted, in pay_period units
  med_amount            numeric,
  max_amount            numeric,
  annual_min            numeric,     -- annualized: hourly x 2,080, weekly x 52, biweekly x 26, monthly x 12
  annual_mid            numeric not null,
  annual_max            numeric,
  is_benchmark_eligible boolean not null,
  exclusion_reason      text,
  check (annual_min is null or annual_max is null or annual_min <= annual_max)
);

with field as (
  select p.job_id, p.pay_period, coalesce(p.currency, 'USD') currency, p.compensation_type,
         p.min_salary, p.med_salary, p.max_salary,
         case p.pay_period when 'HOURLY' then 2080 when 'WEEKLY' then 52 when 'BIWEEKLY' then 26
                           when 'MONTHLY' then 12 when 'YEARLY' then 1 end as k
  from (select distinct on (job_id) * from linkedin_raw.postings order by job_id) p
  where coalesce(p.min_salary, p.med_salary, p.max_salary) is not null
), annual as (
  select *, min_salary * k a_min, max_salary * k a_max,
         coalesce((min_salary + max_salary) / 2.0, med_salary, min_salary, max_salary) * k a_mid
  from field
)
insert into core.compensation
select a.job_id, 'pay_field', a.pay_period, a.currency, a.compensation_type,
       a.min_salary, a.med_salary, a.max_salary,
       round(least(a.a_min, coalesce(a.a_max, a.a_min))), round(a.a_mid), round(greatest(a.a_max, coalesce(a.a_min, a.a_max))),
       (a.currency = 'USD' and a.a_mid between 15000 and 1000000 and coalesce(a.max_salary >= a.min_salary, true)
        and coalesce(a.max_salary <= 4 * a.min_salary, true)),
       case when a.currency <> 'USD' then 'non-USD currency'
            when a.a_mid < 15000 then 'below $15k a year after annualizing'
            when a.a_mid > 1000000 then 'above $1M a year after annualizing'
            when a.max_salary < a.min_salary then 'max below min'
            when a.max_salary > 4 * a.min_salary then 'range wider than 4x (likely a typo)' end
from annual a join core.postings p using (job_id);

insert into core.compensation (job_id, source, pay_period, annual_min, annual_mid, annual_max, is_benchmark_eligible)
select d.job_id, 'description',
       case d.pay_interval when 'hourly' then 'HOURLY' when 'weekly' then 'WEEKLY' when 'monthly' then 'MONTHLY' else 'YEARLY' end,
       d.annual_min, round((d.annual_min + d.annual_max) / 2.0), d.annual_max, true
from linkedin_raw.description_pay d
join core.postings p using (job_id)
where not d.has_pay_field
  and not exists (select 1 from core.compensation c where c.job_id = d.job_id);

-- ---- posting child tables: orphans (job_ids with no posting) are dropped by the FKs ----------
create table core.posting_industries (
  job_id bigint references core.postings on delete cascade,
  industry_id integer references core.industries,
  primary key (job_id, industry_id)
);
insert into core.posting_industries
select distinct j.job_id, j.industry_id from linkedin_raw.job_industries j
join core.postings p using (job_id) join core.industries i on i.industry_id = j.industry_id;

create table core.posting_functions (
  job_id bigint references core.postings on delete cascade,
  function_code text references core.job_functions,
  primary key (job_id, function_code)
);
insert into core.posting_functions
select distinct j.job_id, j.skill_abr from linkedin_raw.job_skills j
join core.postings p using (job_id) join core.job_functions f on f.function_code = j.skill_abr;

create table core.posting_benefits (
  job_id bigint references core.postings on delete cascade,
  benefit_type text not null,
  is_inferred boolean not null,   -- true = LinkedIn inferred it from the text, false = employer tagged it
  primary key (job_id, benefit_type)
);
insert into core.posting_benefits
select distinct on (b.job_id, b.type) b.job_id, b.type, b.inferred = 1
from linkedin_raw.benefits b join core.postings p using (job_id)
order by b.job_id, b.type, b.inferred;

-- ---- indexes for the dashboard filters -------------------------------------------------------
create index on core.postings (role_family);
create index on core.postings (state_code);
create index on core.postings (experience_level);
create index on core.postings (company_id);
create index on core.posting_industries (industry_id);
create index on core.posting_functions (function_code);
create index on core.compensation (annual_mid) where is_benchmark_eligible;
create index on core.company_employee_snapshots (company_id, recorded_at desc);

-- ---- audit: what the redesign kept and dropped ---------------------------------------------
create table core.load_audit as
select 'postings' as item, (select count(*) from linkedin_raw.postings) as raw_rows, (select count(*) from core.postings) as core_rows
union all select 'pay rows (pay field)', (select count(*) from linkedin_raw.salaries), (select count(*) from core.compensation where source = 'pay_field')
union all select 'pay rows (from description text)', (select count(*) from linkedin_raw.description_pay where not has_pay_field), (select count(*) from core.compensation where source = 'description')
union all select 'posting industries', (select count(*) from linkedin_raw.job_industries), (select count(*) from core.posting_industries)
union all select 'posting job functions', (select count(*) from linkedin_raw.job_skills), (select count(*) from core.posting_functions)
union all select 'posting benefits', (select count(*) from linkedin_raw.benefits), (select count(*) from core.posting_benefits)
union all select 'company industries (now IDs)', (select count(*) from linkedin_raw.company_industries), (select count(*) from core.company_industries)
union all select 'employee snapshots', (select count(*) from linkedin_raw.employee_counts), (select count(*) from core.company_employee_snapshots);

analyze;
select * from core.load_audit;
