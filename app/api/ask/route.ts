import { NextResponse } from "next/server";
import { answer } from "@/lib/answer";
import { exec } from "@/lib/db";
import { aiAvailable, aiParse } from "@/lib/ai";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function POST(req: Request) {
  let body: { question?: string; filters?: object; useAI?: boolean };
  try {
    body = await req.json();
  } catch {
    return NextResponse.json({ error: "Send JSON with a question or filters." }, { status: 400 });
  }
  try {
    if (body.useAI && body.question && aiAvailable()) {
      const ai = await aiParse(body.question);
      return NextResponse.json(await answer({ question: body.question }, exec, "ai", ai));
    }
    return NextResponse.json(await answer({ question: body.question, filters: body.filters }, exec));
  } catch (e) {
    const msg = e instanceof Error ? e.message : String(e);
    return NextResponse.json({ error: msg }, { status: 500 });
  }
}

export async function GET() {
  return NextResponse.json({ ai: aiAvailable() });
}
