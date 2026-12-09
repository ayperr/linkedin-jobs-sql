-- =====================================================================================
-- 00  Setup + raw layer
-- Harbor Talent Partners: LinkedIn job postings (Kaggle arshkon/linkedin-job-postings, 2023-24)
-- Run in the Supabase SQL editor. Creates three schemas:
--   linkedin_raw  the 11 source files exactly as delivered (minus long free text, see below)
--   core          the redesigned model (sql/02)
--   analytics     views the insights and dashboards read (sql/03)
-- =====================================================================================

create extension if not exists http with schema extensions;   -- lets SQL download the data files

create schema if not exists linkedin_raw;
create schema if not exists core;
create schema if not exists analytics;

-- ---- raw tables: column names and meaning as in the Kaggle files ------------------------
-- No primary or foreign keys on purpose: this layer records the files as they arrived,
-- problems included, so the diagnosis queries can measure them.
-- description and skills_desc are left out (517 MB of text; Supabase free tier is 500 MB).
-- Pay written inside descriptions was extracted beforehand into linkedin_raw.description_pay.

drop table if exists linkedin_raw.postings, linkedin_raw.salaries, linkedin_raw.benefits, linkedin_raw.job_skills,
  linkedin_raw.job_industries, linkedin_raw.industries, linkedin_raw.skills, linkedin_raw.companies,
  linkedin_raw.company_industries, linkedin_raw.company_specialities, linkedin_raw.employee_counts,
  linkedin_raw.description_pay cascade;

create table linkedin_raw.postings (
  job_id bigint, company_name text, title text, max_salary numeric, pay_period text, location text,
  company_id bigint, views integer, med_salary numeric, min_salary numeric, formatted_work_type text,
  applies integer, original_listed_time bigint, remote_allowed smallint, job_posting_url text,
  application_url text, application_type text, expiry bigint, closed_time bigint,
  formatted_experience_level text, listed_time bigint, posting_domain text, sponsored smallint,
  work_type text, currency text, compensation_type text, normalized_salary numeric, zip_code text, fips text
);
create table linkedin_raw.salaries (
  salary_id bigint, job_id bigint, max_salary numeric, med_salary numeric, min_salary numeric,
  pay_period text, currency text, compensation_type text
);
create table linkedin_raw.benefits (job_id bigint, inferred smallint, type text);
create table linkedin_raw.job_skills (job_id bigint, skill_abr text);
create table linkedin_raw.job_industries (job_id bigint, industry_id bigint);
create table linkedin_raw.industries (industry_id bigint, industry_name text);
create table linkedin_raw.skills (skill_abr text, skill_name text);
create table linkedin_raw.companies (
  company_id bigint, name text, company_size smallint, state text, country text, city text,
  zip_code text, address text, url text
);
create table linkedin_raw.company_industries (company_id bigint, industry text);
create table linkedin_raw.company_specialities (company_id bigint, speciality text);
create table linkedin_raw.employee_counts (company_id bigint, employee_count bigint, follower_count bigint, time_recorded bigint);
-- pay ranges found in description text (prep/prepare.py), one row per posting where found
create table linkedin_raw.description_pay (
  job_id bigint, has_pay_field boolean, annual_min numeric, annual_max numeric, pay_interval text, snippet text
);

-- ---- loader: downloads one JSON chunk from the project's GitHub repo and inserts it ---------
create or replace function linkedin_raw.load_chunk(target regclass, path text)
returns bigint language plpgsql as $$
declare
  base text := 'https://raw.githubusercontent.com/ayperr/linkedin-jobs-sql/main/data/';
  body text;
  n bigint;
begin
  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT', '180');
  select content into body from extensions.http_get(base || path);
  if body is null or left(body, 1) <> '[' then
    raise exception 'download failed for %', path;
  end if;
  execute format('insert into %s select * from json_populate_recordset(null::%s, $1::json)', target, target)
    using body;
  get diagnostics n = row_count;
  return n;
end $$;
