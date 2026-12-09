-- =====================================================================================
-- 02  Redesigned data model (schema core) + transformation from linkedin_raw
-- What changes, and why (each fixes a problem the diagnosis in 03 measures):
--   * one compensation table: pay lived in two places (postings and salaries.csv);
--     now one row per posting, annualized, with its original period, source and eligibility
--   * pay found in description text fills postings with no pay field (source = 'description')
--   * industries: jobs used IDs, companies used free text -> both now reference core.industries
--   * employee counts kept as dated snapshots; analysis picks the one on/before the posting date
--   * staffing agencies flagged, so recruiter ads don't pose as the real employer
--   * primary keys, foreign keys and CHECK constraints: child rows for unknown job_ids are rejected
--   * epoch-millisecond floats -> timestamptz; free-text location -> city + state_code
--   * title -> role_family (rules table), missing experience level inferred from the title (flagged)
-- =====================================================================================

drop schema if exists core cascade;
create schema core;

-- ---- lookups ---------------------------------------------------------------------------
create table core.states (state_code char(2) primary key, state_name text not null unique);
insert into core.states values
 ('AL','Alabama'),('AK','Alaska'),('AZ','Arizona'),('AR','Arkansas'),('CA','California'),('CO','Colorado'),
 ('CT','Connecticut'),('DE','Delaware'),('DC','District of Columbia'),('FL','Florida'),('GA','Georgia'),('HI','Hawaii'),
 ('ID','Idaho'),('IL','Illinois'),('IN','Indiana'),('IA','Iowa'),('KS','Kansas'),('KY','Kentucky'),('LA','Louisiana'),
 ('ME','Maine'),('MD','Maryland'),('MA','Massachusetts'),('MI','Michigan'),('MN','Minnesota'),('MS','Mississippi'),
 ('MO','Missouri'),('MT','Montana'),('NE','Nebraska'),('NV','Nevada'),('NH','New Hampshire'),('NJ','New Jersey'),
 ('NM','New Mexico'),('NY','New York'),('NC','North Carolina'),('ND','North Dakota'),('OH','Ohio'),('OK','Oklahoma'),
 ('OR','Oregon'),('PA','Pennsylvania'),('RI','Rhode Island'),('SC','South Carolina'),('SD','South Dakota'),
 ('TN','Tennessee'),('TX','Texas'),('UT','Utah'),('VT','Vermont'),('VA','Virginia'),('WA','Washington'),
 ('WV','West Virginia'),('WI','Wisconsin'),('WY','Wyoming'),('PR','Puerto Rico');

-- metro names LinkedIn uses that don't contain a state name
create table core.metro_states (metro text primary key, state_code char(2) not null references core.states);
insert into core.metro_states values
 ('New York City Metropolitan Area','NY'),('San Francisco Bay Area','CA'),('Dallas-Fort Worth Metroplex','TX'),
 ('Los Angeles Metropolitan Area','CA'),('Washington DC-Baltimore Area','DC'),('Atlanta Metropolitan Area','GA'),
 ('Greater Houston','TX'),('Greater Chicago Area','IL'),('Nashville Metropolitan Area','TN'),('Greater Boston','MA'),
 ('Denver Metropolitan Area','CO'),('Greater Seattle Area','WA'),('Greater Phoenix Area','AZ'),
 ('Greater Philadelphia','PA'),('Miami-Fort Lauderdale Area','FL'),('Greater Minneapolis-St. Paul Area','MN'),
 ('Detroit Metropolitan Area','MI'),('Charlotte Metro','NC'),('Raleigh-Durham-Chapel Hill Area','NC'),
 ('Greater Tampa Bay Area','FL'),('Greater Orlando','FL'),('Greater St. Louis','MO'),('Greater Pittsburgh Region','PA'),
 ('Salt Lake City Metropolitan Area','UT'),('Portland, Oregon Metropolitan Area','OR'),('Greater Sacramento','CA'),
 ('San Diego Metropolitan Area','CA'),('Greater Indianapolis','IN'),('Kansas City Metropolitan Area','MO'),
 ('Las Vegas Metropolitan Area','NV'),('Greater Cleveland','OH'),('Cincinnati Metropolitan Area','OH'),
 ('Greater Milwaukee','WI'),('Greater Richmond Region','VA'),('Greater Hartford','CT'),('Baltimore City County','MD');

create table core.industries (industry_id integer primary key, industry_name text not null unique);
insert into core.industries
select distinct on (industry_id) industry_id, trim(industry_name) from linkedin_raw.industries
where industry_name is not null order by industry_id;
-- company industry texts missing from the lookup get a new id (only 'Mobile Gaming Apps')
insert into core.industries
select (select max(industry_id) from core.industries) + row_number() over (order by t), t
from (select distinct trim(industry) t from linkedin_raw.company_industries) x
where not exists (select 1 from core.industries i where lower(i.industry_name) = lower(x.t));

-- the Kaggle "skills" file is 35 broad job functions, so it is named for what it is
create table core.job_functions (function_code text primary key, function_name text not null unique);
insert into core.job_functions select skill_abr, skill_name from linkedin_raw.skills;

create table core.company_size_bands (size_band smallint primary key, employees_label text not null);
insert into core.company_size_bands values
 (0,'2–10'),(1,'11–50'),(2,'51–200'),(3,'201–500'),(4,'501–1,000'),(5,'1,001–5,000'),(6,'5,001–10,000'),(7,'10,001+');

-- title -> role family: first matching pattern (lowest priority number) wins
create table core.role_family_rules (priority smallint primary key, role_family text not null, pattern text not null);
insert into core.role_family_rules values
 (1,'Nursing','\y(rn|registered nurse|nurse|lpn|lvn|cna|np)\y|nursing'),
 (2,'Healthcare (other)','physician|therapist|pharmac|medical assistant|technologist|clinical|patient|dental|caregiver|surgical|radiolog|phlebotom|\ymedical\y'),
 (3,'Data Science & ML','data scien|machine learning|\yml\y|\yai\y|artificial intelligence|deep learning|\ynlp\y|computer vision'),
 (4,'Data Engineering','data engineer|analytics engineer|\yetl\y|data architect|big data'),
 (5,'Data & BI Analysis','data analy|business intelligence|\ybi\y|analytics|reporting analyst|business analyst'),
 (6,'DevOps & Cloud','devops|site reliability|\ysre\y|cloud engineer|platform engineer|infrastructure engineer|systems engineer|network engineer'),
 (7,'Security','security|cyber|infosec|penetration'),
 (8,'QA & Test','\yqa\y|quality assurance|test engineer|\ysdet\y|\ytester\y'),
 (9,'Software Engineering','software|developer|programmer|\yswe\y|full[ -]?stack|front[ -]?end|back[ -]?end|\yios\y|android'),
 (10,'Engineering','engineer'),
 (11,'Product & Project Management','product (manager|owner)|project manager|program manager|scrum master|\ypmo\y'),
 (12,'Design & Creative','designer|\yux\y|\yui\y|graphic|creative|art director|video|photograph'),
 (13,'Marketing & Communications','marketing|\ybrand\y|\yseo\y|content|social media|communications|public relations'),
 (14,'Retail & Hospitality','retail|cashier|\ystore\y|barista|server|\ycook\y|\ychef\y|restaurant|hotel|housekeep|sales associate|crew member|bartender|host'),
 (15,'Sales & Business Development','sales|account executive|account manager|business development|\ybdr\y|\ysdr\y|territory'),
 (16,'Finance & Accounting','financ|accountant|accounting|audit|\ytax\y|controller|treasury|bookkeep|\ycpa\y|payroll|underwriter|actuar|\ybank'),
 (17,'Human Resources','human resources|\yhr\y|recruit|talent acquisition|people partner|benefits'),
 (18,'Legal','attorney|lawyer|paralegal|legal|counsel'),
 (19,'Education','teacher|tutor|professor|instructor|faculty|educat|school'),
 (20,'Transportation & Logistics','driver|\ycdl\y|truck|logistic|warehouse|forklift|delivery|dispatch|supply chain|material handler'),
 (21,'Skilled Trades & Maintenance','technician|mechanic|electrician|plumber|hvac|maintenance|carpenter|welder|installer|construction'),
 (22,'Manufacturing & Production','operator|assembl|production|machinist|manufactur'),
 (23,'Customer Service & Operations','customer (service|success|support)|call center|help ?desk|operations|support specialist'),
 (24,'Administrative','administrative|receptionist|office (manager|assistant)|executive assistant|clerk|coordinator|assistant'),
 (25,'Management','manager|director|supervisor|\ylead\y|head of|president|chief');

-- ---- companies ------------------------------------------------------------------------
create table core.companies (
  company_id         bigint primary key,
  name               text not null,
  size_band          smallint references core.company_size_bands,
  hq_city            text,
  hq_state           text,
  hq_country         text,
  is_staffing_agency boolean not null default false
);
insert into core.companies
select c.company_id, coalesce(nullif(trim(c.name), ''), 'Company ' || c.company_id), c.company_size,
       nullif(trim(c.city), '0'), nullif(trim(c.state), '0'), nullif(trim(c.country), '0'),
       exists (select 1 from linkedin_raw.company_industries ci
               where ci.company_id = c.company_id and ci.industry ilike 'Staffing and Recruiting')
from (select distinct on (company_id) * from linkedin_raw.companies order by company_id) c;

create table core.company_industries (
  company_id  bigint  references core.companies on delete cascade,
  industry_id integer references core.industries,
  primary key (company_id, industry_id)
);
insert into core.company_industries
select distinct ci.company_id, i.industry_id
from linkedin_raw.company_industries ci
join core.industries i on lower(i.industry_name) = lower(trim(ci.industry))
join core.companies c on c.company_id = ci.company_id;

create table core.company_specialities (
  company_id bigint references core.companies on delete cascade,
  speciality text not null,
  primary key (company_id, speciality)
);
insert into core.company_specialities
select distinct s.company_id, trim(s.speciality) from linkedin_raw.company_specialities s
join core.companies c using (company_id) where nullif(trim(s.speciality), '') is not null;

create table core.company_employee_snapshots (
  company_id     bigint references core.companies on delete cascade,
  recorded_at    timestamptz not null,
  employee_count integer check (employee_count >= 0),
  follower_count integer check (follower_count >= 0),
  primary key (company_id, recorded_at)
);
insert into core.company_employee_snapshots
select distinct on (e.company_id, e.time_recorded) e.company_id, to_timestamp(e.time_recorded),
       e.employee_count, e.follower_count
from linkedin_raw.employee_counts e join core.companies c using (company_id)
order by e.company_id, e.time_recorded;

-- ---- postings ---------------------------------------------------------------------------
create table core.postings (
  job_id                    bigint primary key,
  company_id                bigint references core.companies,          -- null = employer unknown
  title                     text not null,
  role_family               text not null,
  location                  text,
  city                      text,
  state_code                char(2) references core.states,
  work_type                 text not null check (work_type in ('Full-time','Part-time','Contract','Temporary','Internship','Volunteer','Other')),
  experience_level          text not null check (experience_level in ('Internship','Entry level','Associate','Mid-Senior level','Director','Executive','Unknown')),
  experience_level_source   text not null check (experience_level_source in ('linkedin','title','none')),
  is_remote_flagged         boolean not null,   -- LinkedIn only records "remote allowed"; blank is not "on-site"
  application_type          text,
  posted_by_staffing_agency boolean not null,
  listed_at                 timestamptz not null,
  original_listed_at        timestamptz,
  expires_at                timestamptz,
  views                     integer check (views >= 0),
  applies                   integer check (applies >= 0),  -- null = not recorded (81% of postings)
  job_posting_url           text,
  check (applies is null or views is null or applies <= views)
);

insert into core.postings
select p.job_id,
       c.company_id,
       coalesce(nullif(trim(p.title), ''), 'Untitled'),
       coalesce((select r.role_family from core.role_family_rules r
                 where p.title ~* r.pattern order by r.priority limit 1), 'Other'),
       p.location,
       case when p.location ~ '^[^,]+, [A-Z]{2}$' then split_part(p.location, ',', 1)
            when p.location ~ '^[^,]+, [^,]+, United States$' then split_part(p.location, ',', 1) end,
       coalesce(
         (select s.state_code from core.states s where s.state_code = substring(p.location from ', ([A-Z]{2})$')),
         (select m.state_code from core.metro_states m where m.metro = p.location),
         (select s.state_code from core.states s where p.location ~* ('\y' || s.state_name || '\y')
           and p.location !~* 'washington dc' order by length(s.state_name) desc limit 1)),
       coalesce(p.formatted_work_type, 'Other'),
       coalesce(p.formatted_experience_level,
         case when p.title ~* '\yintern(ship)?\y' then 'Internship'
              when p.title ~* '\y(chief|vp|vice president|svp|evp|president)\y' then 'Executive'
              when p.title ~* '\y(director|head of)\y' then 'Director'
              when p.title ~* '\y(senior|sr\.?|lead|principal|staff|manager)\y' then 'Mid-Senior level'
              when p.title ~* '\y(junior|jr\.?|entry|trainee|apprentice|graduate)\y' then 'Entry level'
              else 'Unknown' end),
       case when p.formatted_experience_level is not null then 'linkedin'
            when p.title ~* '\y(intern|internship|chief|vp|vice president|svp|evp|president|director|head of|senior|sr\.?|lead|principal|staff|manager|junior|jr\.?|entry|trainee|apprentice|graduate)\y'
              then 'title' else 'none' end,
       coalesce(p.remote_allowed = 1, false),
       p.application_type,
       coalesce(c.is_staffing_agency, false),
       to_timestamp(p.listed_time / 1000.0),
       to_timestamp(p.original_listed_time / 1000.0),
       to_timestamp(p.expiry / 1000.0),
       p.views,
       case when p.applies <= coalesce(p.views, p.applies) then p.applies end,
       p.job_posting_url
from (select distinct on (job_id) * from linkedin_raw.postings order by job_id) p
left join core.companies c on c.company_id = p.company_id;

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
       (a.currency = 'USD' and a.a_mid between 15000 and 1000000 and coalesce(a.max_salary >= a.min_salary, true)),
       case when a.currency <> 'USD' then 'non-USD currency'
            when a.a_mid < 15000 then 'below $15k a year after annualizing'
            when a.a_mid > 1000000 then 'above $1M a year after annualizing'
            when a.max_salary < a.min_salary then 'max below min' end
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
