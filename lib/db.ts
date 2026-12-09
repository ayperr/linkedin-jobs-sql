import { Pool } from "pg";
import type { Exec } from "./answer";

let pool: Pool | null = null;

export function connectionString() {
  return process.env.DATABASE_URL || process.env.POSTGRES_URL || process.env.POSTGRES_PRISMA_URL || "";
}

function getPool() {
  if (pool) return pool;
  const cs = connectionString();
  if (!cs) throw new Error("No database configured. Set DATABASE_URL (or connect Supabase in Vercel, which sets POSTGRES_URL).");
  const local = /localhost|127\.0\.0\.1|host=\/|@\/|^postgres(ql)?:\/\/[^@]*@?\/?$/.test(cs);
  pool = new Pool({
    connectionString: cs.replace(/[?&]sslmode=[^&]*/g, ""),
    ssl: local ? undefined : { rejectUnauthorized: false },
    max: 3, // Supabase's free-tier pooler is small; serverless instances each hold their own pool
    query_timeout: 20000, // client-side; poolers reject a statement_timeout startup parameter
  });
  return pool;
}

export const exec: Exec = async (sql, params) => {
  const res = await getPool().query(sql, params as unknown[]);
  return res.rows;
};
