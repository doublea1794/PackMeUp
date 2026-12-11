import { airlineByCode } from "../lib/airlines.js";
import { dueForCheck } from "../lib/policy.js";
import { checkAirline } from "../lib/refresh.js";
import { allPolicies, rebuildCombined, recentlyFailed, recordFailure, savePolicy } from "../lib/storage.js";

/** Airlines checked per run. The cron runs daily, so each airline comes up about once a week. */
const perRun = Number(process.env.CHECKS_PER_RUN ?? 8);

/**
 * The weekly check, run daily by Vercel Cron (vercel.json): every stored airline whose last check
 * is a week old gets its page read again. Unchanged pages cost no AI. A failed check keeps the
 * last good policy and waits a day before trying again.
 */
export async function GET(request: Request): Promise<Response> {
  if (request.headers.get("authorization") !== `Bearer ${process.env.CRON_SECRET}`) {
    return new Response("Unauthorized", { status: 401 });
  }

  const now = new Date();
  const results: Array<{ code: string; outcome: string }> = [];
  for (const existing of dueForCheck(await allPolicies(), now, perRun)) {
    const airline = airlineByCode(existing.code);
    if (!airline) continue; // taken off the list: keep serving its last policy
    if (await recentlyFailed(airline.code, now)) {
      results.push({ code: airline.code, outcome: "waiting after a failure" });
      continue;
    }
    try {
      const { policy, usedAI } = await checkAirline(airline, existing, now);
      await savePolicy(policy);
      const changed = policy.changedAt === policy.checkedAt;
      results.push({ code: airline.code, outcome: !usedAI ? "page unchanged" : changed ? "counts changed" : "same counts" });
    } catch (error) {
      await recordFailure(airline.code, String(error), now);
      results.push({ code: airline.code, outcome: `failed: ${String(error)}` });
    }
  }
  if (results.length === 0) await rebuildCombined();
  console.log(JSON.stringify({ event: "airline_policy_refresh", results }));
  return Response.json({ checked: results });
}
