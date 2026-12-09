# Harbor Talent Partners: LinkedIn job postings, SQL project

Fictional client brief: Harbor Talent Partners, a recruiting firm, needs a repeatable way to advise hiring teams
**what pay range to post** and **which job ads to review first** when applicant response is weak.

Data: [LinkedIn Job Postings 2023–24](https://www.kaggle.com/datasets/arshkon/linkedin-job-postings) (Arsh Koneru, CC BY-SA 4.0),
loaded into PostgreSQL on Supabase. All cleaning, the redesigned model and every insight are SQL in `sql/`.

| Step | File |
|---|---|
| Raw layer + loader | `sql/00_setup_and_raw.sql`, `sql/01_load_raw.sql` |
| Data prep (splits files, pulls pay out of descriptions) | `prep/prepare.py` |

`data/` holds the Kaggle files as JSON chunks (descriptions removed to fit Supabase's free tier). License: CC BY-SA 4.0, same as the source.
