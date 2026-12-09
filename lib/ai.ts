// Optional: ask Claude to fill the same Filters object when the rules miss something.
// The model never writes SQL; its output is whitelisted by sanitize() and then parameterized.
import type { Filters } from "./parse";
import { APPLICATION_TYPES, LEVELS, ROLE_FAMILIES, WORK_TYPES } from "./vocab";

const arr = (items: object) => ({ type: "array", items });
const SCHEMA = {
  type: "object",
  properties: {
    states: { ...arr({ type: "string" }), description: "Two-letter US state codes" },
    salaryMin: { type: ["number", "null"], description: "Annual USD; convert hourly x2080" },
    salaryMax: { type: ["number", "null"], description: "Annual USD" },
    levels: arr({ type: "string", enum: LEVELS }),
    roles: arr({ type: "string", enum: ROLE_FAMILIES }),
    remote: { type: ["boolean", "null"] },
    workTypes: arr({ type: "string", enum: WORK_TYPES }),
    industries: { ...arr({ type: "string" }), description: "Short LinkedIn industry keywords, e.g. 'Hospitals and Health Care'" },
    companies: arr({ type: "string" }),
    titleTerms: { ...arr({ type: "string" }), description: "Words the job title must contain" },
    payListed: { type: ["boolean", "null"], description: "true = only ads that state pay, false = only ads without pay" },
    appTypes: arr({ type: "string", enum: APPLICATION_TYPES }),
    excludeStaffing: { type: "boolean" },
    sort: { type: "string", enum: ["pay_desc", "pay_asc", "recent", "engagement"] },
  },
};

export const aiAvailable = () => !!process.env.ANTHROPIC_API_KEY;

export async function aiParse(question: string): Promise<Partial<Filters>> {
  const res = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "content-type": "application/json",
      "x-api-key": process.env.ANTHROPIC_API_KEY as string,
      "anthropic-version": "2023-06-01",
    },
    body: JSON.stringify({
      model: process.env.ANTHROPIC_MODEL || "claude-haiku-5-5",
      max_tokens: 800,
      tools: [{ name: "set_filters", description: "Filters for a US LinkedIn job-postings database (2023-24).", input_schema: SCHEMA }],
      tool_choice: { type: "tool", name: "set_filters" },
      messages: [{ role: "user", content: `Turn this recruiter question into filters. Only set what the question asks for.\n\nQuestion: ${question}` }],
    }),
  });
  if (!res.ok) throw new Error(`Claude API error ${res.status}`);
  const body = await res.json();
  const tool = body.content?.find((c: { type: string }) => c.type === "tool_use");
  return (tool?.input ?? {}) as Partial<Filters>;
}
