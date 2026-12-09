"use client";
import Dashboard from "@/components/Dashboard";
import type { AskRequest, AskResponse } from "@/lib/answer";

async function run(req: AskRequest & { useAI?: boolean }): Promise<AskResponse> {
  const r = await fetch("/api/ask", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(req), cache: "no-store" });
  return r.json();
}

export default function Client({ aiEnabled }: { aiEnabled: boolean }) {
  return <Dashboard run={run} aiEnabled={aiEnabled} />;
}
