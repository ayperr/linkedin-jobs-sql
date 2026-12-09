import { NextResponse } from "next/server";
import { exec } from "@/lib/db";

// Live-data demo: adds or removes ONE fixed test posting (job_id 999000000001) so the class can watch the
// market dashboard recalculate. It can only ever touch this one row.
export const dynamic = "force-dynamic";

const TEST_ID = 999000000001;

async function present() {
  const rows = await exec(`SELECT count(*)::int AS n FROM core.postings WHERE job_id = $1`, [TEST_ID]);
  return Number(rows[0]?.n ?? 0) > 0;
}

export async function GET() {
  try {
    return NextResponse.json({ present: await present() });
  } catch (e) {
    return NextResponse.json({ error: e instanceof Error ? e.message : String(e) }, { status: 500 });
  }
}

export async function POST(req: Request) {
  try {
    const { action } = (await req.json()) as { action?: string };
    if (action === "add") {
      await exec(
        `INSERT INTO core.postings (job_id, company_id, title, role_family, location, city, state_code, work_type,
           experience_level, experience_level_source, is_remote_flagged, application_type, posted_by_staffing_agency,
           listed_at, views, applies)
         VALUES ($1, NULL, 'Data Analyst (DEMO TEST POSTING)', 'Data & BI Analysis', 'Denver, CO', 'Denver', 'CO',
           'Full-time', 'Mid-Senior level', 'linkedin', false, 'SimpleOnsiteApply', false, now(), 100, 10)
         ON CONFLICT (job_id) DO NOTHING`, [TEST_ID]);
      await exec(
        `INSERT INTO core.compensation (job_id, source, pay_period, min_amount, max_amount, annual_min, annual_mid, annual_max,
           is_benchmark_eligible)
         VALUES ($1, 'pay_field', 'YEARLY', 95000, 115000, 95000, 105000, 115000, true)
         ON CONFLICT (job_id) DO NOTHING`, [TEST_ID]);
    } else if (action === "remove") {
      // compensation and the other child rows go with it: ON DELETE CASCADE
      await exec(`DELETE FROM core.postings WHERE job_id = $1`, [TEST_ID]);
    } else {
      return NextResponse.json({ error: "action must be add or remove" }, { status: 400 });
    }
    return NextResponse.json({ present: await present() });
  } catch (e) {
    return NextResponse.json({ error: e instanceof Error ? e.message : String(e) }, { status: 500 });
  }
}
