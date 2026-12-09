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


select count(*) as companies_loaded from core.companies;
