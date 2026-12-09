-- =====================================================================================
-- 05  Step 5 (part 1): add a second snapshot of the market, spring 2026
-- Source: research scrape of public LinkedIn job pages, Mar 20 - Apr 18 2026, 26 US metros
-- (Zenodo record 20321172, CC BY 4.0), de-duplicated to 311,270 postings. Pay is real pay only
-- (posted, or read from the description with the same parser used for 2024); estimates excluded.
-- The same core.role_family_rules classify both years, so the comparison is like for like.
-- Caveat: 2024 is a broad sample of all LinkedIn postings; 2026 comes from 28 job searches in
-- 26 metros, so compare within role families and states, not total volumes.
-- =====================================================================================

create schema if not exists market_2026;
drop table if exists market_2026.postings cascade;
create table market_2026.postings (
  job_id bigint primary key,
  title text not null,
  state_code char(2) references core.states,
  experience_level text not null,
  is_remote boolean not null,
  work_type text,
  first_seen date not null,
  metro text,
  pay_source text check (pay_source in ('posted','extracted')),
  annual_mid integer,
  role_family text
);
alter table market_2026.postings enable row level security;

-- staging table for the JSON chunks (dropped again in 05b)
drop table if exists market_2026.stage;
create unlogged table market_2026.stage (job_id bigint, title text, state_code text, experience_level text, is_remote boolean,
  work_type text, first_seen date, metro text, pay_source text, annual_mid integer);

select linkedin_raw.load_chunk('market_2026.stage', 'postings_2026/00.json');
select linkedin_raw.load_chunk('market_2026.stage', 'postings_2026/01.json');
select linkedin_raw.load_chunk('market_2026.stage', 'postings_2026/02.json');
select linkedin_raw.load_chunk('market_2026.stage', 'postings_2026/03.json');
select linkedin_raw.load_chunk('market_2026.stage', 'postings_2026/04.json');
select linkedin_raw.load_chunk('market_2026.stage', 'postings_2026/05.json');
select linkedin_raw.load_chunk('market_2026.stage', 'postings_2026/06.json');
select linkedin_raw.load_chunk('market_2026.stage', 'postings_2026/07.json');
select linkedin_raw.load_chunk('market_2026.stage', 'postings_2026/08.json');
select linkedin_raw.load_chunk('market_2026.stage', 'postings_2026/09.json');
select linkedin_raw.load_chunk('market_2026.stage', 'postings_2026/10.json');
select linkedin_raw.load_chunk('market_2026.stage', 'postings_2026/11.json');
select linkedin_raw.load_chunk('market_2026.stage', 'postings_2026/12.json');
select linkedin_raw.load_chunk('market_2026.stage', 'postings_2026/13.json');

select count(*) as rows_staged from market_2026.stage;
