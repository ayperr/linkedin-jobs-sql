-- =====================================================================================
-- 01  Load the raw files into linkedin_raw (run after 00). Each line downloads one chunk
--     from GitHub and inserts it; the final query checks the row counts against the files.
-- =====================================================================================

-- industries: 422 rows
truncate linkedin_raw.industries;
select linkedin_raw.load_chunk('linkedin_raw.industries', 'industries/00.json');

-- skills: 35 rows
truncate linkedin_raw.skills;
select linkedin_raw.load_chunk('linkedin_raw.skills', 'skills/00.json');

-- companies: 24,473 rows
truncate linkedin_raw.companies;
select linkedin_raw.load_chunk('linkedin_raw.companies', 'companies/00.json');

-- company_industries: 24,375 rows
truncate linkedin_raw.company_industries;
select linkedin_raw.load_chunk('linkedin_raw.company_industries', 'company_industries/00.json');

-- company_specialities: 169,387 rows
truncate linkedin_raw.company_specialities;
select linkedin_raw.load_chunk('linkedin_raw.company_specialities', 'company_specialities/00.json');
select linkedin_raw.load_chunk('linkedin_raw.company_specialities', 'company_specialities/01.json');

-- employee_counts: 35,787 rows
truncate linkedin_raw.employee_counts;
select linkedin_raw.load_chunk('linkedin_raw.employee_counts', 'employee_counts/00.json');

-- postings: 123,849 rows
truncate linkedin_raw.postings;
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/00.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/01.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/02.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/03.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/04.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/05.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/06.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/07.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/08.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/09.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/10.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/11.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/12.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/13.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/14.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/15.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/16.json');
select linkedin_raw.load_chunk('linkedin_raw.postings', 'postings/17.json');

-- salaries: 40,785 rows
truncate linkedin_raw.salaries;
select linkedin_raw.load_chunk('linkedin_raw.salaries', 'salaries/00.json');
select linkedin_raw.load_chunk('linkedin_raw.salaries', 'salaries/01.json');

-- benefits: 67,943 rows
truncate linkedin_raw.benefits;
select linkedin_raw.load_chunk('linkedin_raw.benefits', 'benefits/00.json');

-- job_skills: 213,768 rows
truncate linkedin_raw.job_skills;
select linkedin_raw.load_chunk('linkedin_raw.job_skills', 'job_skills/00.json');
select linkedin_raw.load_chunk('linkedin_raw.job_skills', 'job_skills/01.json');

-- job_industries: 164,808 rows
truncate linkedin_raw.job_industries;
select linkedin_raw.load_chunk('linkedin_raw.job_industries', 'job_industries/00.json');
select linkedin_raw.load_chunk('linkedin_raw.job_industries', 'job_industries/01.json');

-- description_pay: 37,588 rows
truncate linkedin_raw.description_pay;
select linkedin_raw.load_chunk('linkedin_raw.description_pay', 'description_pay/00.json');

-- check: every table should match the expected count
select t as table_name, expected, loaded, expected = loaded as ok from (values
  ('industries', 422, (select count(*) from linkedin_raw.industries)),
  ('skills', 35, (select count(*) from linkedin_raw.skills)),
  ('companies', 24473, (select count(*) from linkedin_raw.companies)),
  ('company_industries', 24375, (select count(*) from linkedin_raw.company_industries)),
  ('company_specialities', 169387, (select count(*) from linkedin_raw.company_specialities)),
  ('employee_counts', 35787, (select count(*) from linkedin_raw.employee_counts)),
  ('postings', 123849, (select count(*) from linkedin_raw.postings)),
  ('salaries', 40785, (select count(*) from linkedin_raw.salaries)),
  ('benefits', 67943, (select count(*) from linkedin_raw.benefits)),
  ('job_skills', 213768, (select count(*) from linkedin_raw.job_skills)),
  ('job_industries', 164808, (select count(*) from linkedin_raw.job_industries)),
  ('description_pay', 37588, (select count(*) from linkedin_raw.description_pay))
) v(t, expected, loaded);
