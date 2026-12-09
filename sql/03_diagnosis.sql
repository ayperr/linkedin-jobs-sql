-- =====================================================================================
-- 03  Diagnosis: data-quality scorecard of the files as delivered (linkedin_raw)
-- One row per problem: what we measured, the number, and what the redesign does about it.
-- =====================================================================================

create or replace view analytics.data_quality_scorecard as
with p as (select * from linkedin_raw.postings),
n as (select count(*)::numeric total from p)
select * from (values
  -- missing values
  (1, 'Missing data', 'Postings with no application count',
      (select round(100 * count(*) filter (where applies is null) / n.total, 1) from p, n group by n.total), '%',
      'Kept as unknown (not zero); engagement uses only postings with applies and views > 0'),
  (2, 'Missing data', 'Postings with no pay field',
      (select round(100 * count(*) filter (where coalesce(min_salary, med_salary, max_salary) is null) / n.total, 1) from p, n group by n.total), '%',
      'Pay ranges read from description text fill 14,528 more postings; source is labelled'),
  (3, 'Missing data', 'Postings with no experience level',
      (select round(100 * count(*) filter (where formatted_experience_level is null) / n.total, 1) from p, n group by n.total), '%',
      'Inferred from title words where possible (flagged experience_level_source = title)'),
  (4, 'Missing data', 'Postings with no remote flag',
      (select round(100 * count(*) filter (where remote_allowed is null) / n.total, 1) from p, n group by n.total), '%',
      'LinkedIn only records "remote allowed"; blank means not flagged, not "on-site"'),
  (5, 'Missing data', 'Postings with no company',
      (select round(100 * count(*) filter (where company_id is null) / n.total, 1) from p, n group by n.total), '%',
      'company_id nullable: employer unknown'),
  -- pay inconsistencies
  (6, 'Pay', 'Pay stored twice (postings and salaries.csv), identical rows',
      (select count(*) from linkedin_raw.salaries s join p using (job_id)
       where s.max_salary is not distinct from p.max_salary and s.min_salary is not distinct from p.min_salary
         and s.med_salary is not distinct from p.med_salary), 'rows',
      'One core.compensation row per posting'),
  (7, 'Pay', 'Pay periods mixed (hourly, weekly, biweekly, monthly, yearly)',
      (select count(distinct pay_period) from p where pay_period is not null), 'periods',
      'Annualized with stated multipliers; original period and amounts kept'),
  (8, 'Pay', 'Normalized salary under $10k a year',
      (select count(*) from p where normalized_salary < 10000), 'postings',
      'Flagged not benchmark-eligible with a reason'),
  (9, 'Pay', 'Normalized salary over $1M a year',
      (select count(*) from p where normalized_salary > 1000000), 'postings',
      'Flagged not benchmark-eligible with a reason'),
  (10, 'Pay', 'Pay in a currency other than USD',
      (select count(*) from p where currency is not null and currency <> 'USD'), 'postings',
      'Kept, excluded from USD benchmarks'),
  -- relationships
  (11, 'Relationships', 'Child rows pointing to job_ids that are not in postings',
      (select count(*) from linkedin_raw.salaries where job_id not in (select job_id from p))
      + (select count(*) from linkedin_raw.job_skills where job_id not in (select job_id from p))
      + (select count(*) from linkedin_raw.job_industries where job_id not in (select job_id from p))
      + (select count(*) from linkedin_raw.benefits where job_id not in (select job_id from p)), 'rows',
      'Foreign keys: rows for unknown postings are rejected'),
  (12, 'Relationships', 'Industry stored as ID for jobs but as text for companies',
      (select count(distinct industry) from linkedin_raw.company_industries), 'distinct texts',
      'Mapped to core.industries IDs (143 of 144 matched; 1 added)'),
  (13, 'Relationships', 'Companies with several employee-count snapshots',
      (select count(*) from (select company_id from linkedin_raw.employee_counts group by 1 having count(*) > 1) x), 'companies',
      'Dated snapshots; analysis uses the one on or before the posting date'),
  (14, 'Relationships', 'Postings by staffing agencies (real employer hidden)',
      (select count(*) from p join linkedin_raw.company_industries ci using (company_id) where ci.industry = 'Staffing and Recruiting'), 'postings',
      'Flag posted_by_staffing_agency'),
  -- format
  (15, 'Format', 'Location not in "City, ST" form',
      (select count(*) from p where location !~ ', [A-Z]{2}$'), 'postings',
      'state_code parsed from state names and metro areas (93% resolved)'),
  (16, 'Format', 'Timestamps stored as epoch milliseconds (float)',
      (select count(*) from p where listed_time is not null), 'postings',
      'timestamptz columns'),
  (17, 'Format', '"skills" file is 35 broad job functions, not skills',
      (select count(*) from linkedin_raw.skills), 'categories',
      'Renamed core.job_functions; structured skills recommended'),
  (18, 'Format', 'Columns with no information (sponsored always 0)',
      (select count(*) from p where sponsored = 0), 'postings',
      'Dropped from the model')
) as t(id, area, issue, value, unit, fix);

select * from analytics.data_quality_scorecard order by id;
