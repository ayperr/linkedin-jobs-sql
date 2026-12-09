import Client from "./client";
import { aiAvailable } from "@/lib/ai";

export const dynamic = "force-dynamic";

export default function Page() {
  return (
    <>
      <div className="page page-head">
        <h1>What should this job pay, and will people apply?</h1>
        <p className="lede">Ask about any role, state or pay range. The question becomes SQL against 123,849 LinkedIn postings
          (2023–24) in PostgreSQL, and every number below is recalculated live, so a new or edited posting shows up on refresh.</p>
      </div>
      <Client aiEnabled={aiAvailable()} />
    </>
  );
}
