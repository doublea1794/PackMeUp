import { airlineByCode } from "../lib/airlines.js";
import { toPublic } from "../lib/policy.js";
import { checkAirline } from "../lib/refresh.js";
import {
  countNewPull, isLocked, lock, newPullsToday, readCombined, readPolicy, recentlyFailed, recordFailure, savePolicy, unlock,
} from "../lib/storage.js";

/** New airlines pulled per day, across all users. Set NEW_PULLS_PER_DAY to change it. */
const dailyLimit = Number(process.env.NEW_PULLS_PER_DAY ?? 20);

/** GET: every airline's policy, as the app reads it. Cached at the edge for an hour. */
export async function GET(): Promise<Response> {
  return Response.json(await readCombined(), {
    headers: { "cache-control": "public, s-maxage=3600, stale-while-revalidate=86400" },
  });
}

/**
 * POST {"code": "DL"}: one airline's policy. An airline nobody has picked before is pulled now
 * (one AI call) and from then on is part of the weekly check. Only airlines in data/airlines.json
 * are accepted, so the most this can ever pull is one per listed airline, plus retries after failures.
 *
 * 200 {policy}, 202 {status: "pending"} while another request is pulling it,
 * 404 unknown airline, 503 {status: "unavailable"} when it failed recently or today's limit is reached.
 */
export async function POST(request: Request): Promise<Response> {
  const body = (await request.json().catch(() => null)) as { code?: unknown } | null;
  const airline = typeof body?.code === "string" ? airlineByCode(body.code) : undefined;
  if (!airline) return Response.json({ error: "unknown airline" }, { status: 404 });

  const existing = await readPolicy(airline.code);
  if (existing) return Response.json({ policy: toPublic(existing) });

  const now = new Date();
  if (await isLocked(airline.code, now)) return Response.json({ status: "pending" }, { status: 202 });
  if (await recentlyFailed(airline.code, now) || (await newPullsToday(now)) >= dailyLimit) {
    return Response.json({ status: "unavailable" }, { status: 503 });
  }

  await lock(airline.code, now);
  await countNewPull(now);
  try {
    const { policy } = await checkAirline(airline, null, now);
    await savePolicy(policy);
    return Response.json({ policy: toPublic(policy) });
  } catch (error) {
    console.error(JSON.stringify({ event: "airline_policy_pull_failed", airline: airline.code, error: String(error) }));
    await recordFailure(airline.code, String(error), now);
    return Response.json({ status: "unavailable" }, { status: 503 });
  } finally {
    await unlock(airline.code);
  }
}
