-- =====================================================================================
-- 02b  Postings: title -> role family, location -> state, inferred experience level
-- (part of the redesigned model; run 02a, 02b, 02c in order)
-- =====================================================================================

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

-- role family and state are worked out once per distinct title / location (72k titles, 8.5k
-- locations) instead of once per posting; the maps are kept so the rules can be audited
create table core.title_role_map as
select t.title, coalesce(x.role_family, 'Other') as role_family
from (select distinct coalesce(nullif(trim(title), ''), 'Untitled') as title from linkedin_raw.postings) t
left join lateral (select r.role_family from core.role_family_rules r
                   where t.title ~* r.pattern order by r.priority limit 1) x on true;
alter table core.title_role_map add primary key (title);

create table core.location_state_map as
select l.location,
       case when l.location ~ '^[^,]+, [A-Z]{2}$' then split_part(l.location, ',', 1)
            when l.location ~ '^[^,]+, [^,]+, United States$' then split_part(l.location, ',', 1) end as city,
       coalesce(
         (select s.state_code from core.states s where s.state_code = substring(l.location from ', ([A-Z]{2})$')),
         (select m.state_code from core.metro_states m where m.metro = l.location),
         (select s.state_code from core.states s where l.location ~* ('\y' || s.state_name || '\y')
           and l.location !~* 'washington dc' order by length(s.state_name) desc limit 1)) as state_code
from (select distinct location from linkedin_raw.postings where location is not null) l;
alter table core.location_state_map add primary key (location);

insert into core.postings
select p.job_id,
       c.company_id,
       coalesce(nullif(trim(p.title), ''), 'Untitled'),
       tr.role_family,
       p.location,
       lm.city,
       lm.state_code,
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
left join core.companies c on c.company_id = p.company_id
join core.title_role_map tr on tr.title = coalesce(nullif(trim(p.title), ''), 'Untitled')
left join core.location_state_map lm on lm.location = p.location;

select count(*) as postings_loaded from core.postings;
