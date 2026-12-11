import { BlobNotFoundError, head, list, put } from "@vercel/blob";
import type { StoredPolicy } from "./policy.js";
import { toPublic } from "./policy.js";

// Everything lives in one Vercel Blob store (BLOB_READ_WRITE_TOKEN in the environment):
//   policies/DL.json             one airline's policy, with its page hash
//   airline-bag-policies.json    every policy, as the app reads it
//   locks/DL.json                a new-airline pull in progress
//   failures/DL.json             a pull that failed, so it isn't retried straight away
//   meta/new-pulls-2026-12-11.json   how many new airlines were pulled that day

const writeOptions = {
  access: "public" as const,
  addRandomSuffix: false,
  allowOverwrite: true,
  contentType: "application/json",
  cacheControlMaxAge: 60,
};

export const combinedPath = "airline-bag-policies.json";

async function readJSON<T>(pathname: string): Promise<T | null> {
  try {
    const blob = await head(pathname);
    // The query string skips any cached copy, so a read right after a write sees it.
    const response = await fetch(`${blob.url}?v=${Date.now()}`, { cache: "no-store" });
    return response.ok ? ((await response.json()) as T) : null;
  } catch (error) {
    if (error instanceof BlobNotFoundError) return null;
    throw error;
  }
}

async function writeJSON(pathname: string, value: unknown): Promise<void> {
  await put(pathname, JSON.stringify(value, null, 2), writeOptions);
}

export async function readPolicy(code: string): Promise<StoredPolicy | null> {
  return readJSON<StoredPolicy>(`policies/${code}.json`);
}

export async function allPolicies(): Promise<StoredPolicy[]> {
  const policies: StoredPolicy[] = [];
  let cursor: string | undefined;
  do {
    const page = await list({ prefix: "policies/", cursor });
    for (const blob of page.blobs) {
      const response = await fetch(`${blob.url}?v=${Date.now()}`, { cache: "no-store" });
      if (response.ok) policies.push((await response.json()) as StoredPolicy);
    }
    cursor = page.hasMore ? page.cursor : undefined;
  } while (cursor);
  return policies;
}

/** Saves one policy, then rebuilds the file the app reads. */
export async function savePolicy(policy: StoredPolicy): Promise<void> {
  await writeJSON(`policies/${policy.code}.json`, policy);
  await rebuildCombined();
}

export async function rebuildCombined(): Promise<void> {
  const policies = (await allPolicies()).sort((a, b) => a.name.localeCompare(b.name));
  await put(combinedPath, JSON.stringify({ updatedAt: new Date().toISOString(), policies: policies.map(toPublic) }), {
    ...writeOptions,
    cacheControlMaxAge: 3600,
  });
}

export async function readCombined(): Promise<unknown> {
  return (await readJSON<unknown>(combinedPath)) ?? { updatedAt: null, policies: [] };
}

// MARK: Guards against repeated AI calls

const lockMs = 5 * 60 * 1000;
const failureCooldownMs = 24 * 60 * 60 * 1000;

/** True when another request started pulling this airline in the last 5 minutes. */
export async function isLocked(code: string, now: Date): Promise<boolean> {
  const lock = await readJSON<{ at: string }>(`locks/${code}.json`);
  return lock !== null && now.getTime() - Date.parse(lock.at) < lockMs;
}

export async function lock(code: string, now: Date): Promise<void> {
  await writeJSON(`locks/${code}.json`, { at: now.toISOString() });
}

export async function unlock(code: string): Promise<void> {
  await writeJSON(`locks/${code}.json`, { at: new Date(0).toISOString() });
}

/** True when a pull for this airline failed within the last day. */
export async function recentlyFailed(code: string, now: Date): Promise<boolean> {
  const failure = await readJSON<{ at: string }>(`failures/${code}.json`);
  return failure !== null && now.getTime() - Date.parse(failure.at) < failureCooldownMs;
}

export async function recordFailure(code: string, reason: string, now: Date): Promise<void> {
  await writeJSON(`failures/${code}.json`, { at: now.toISOString(), reason });
}

function dayKey(now: Date): string {
  return `meta/new-pulls-${now.toISOString().slice(0, 10)}.json`;
}

export async function newPullsToday(now: Date): Promise<number> {
  return (await readJSON<{ count: number }>(dayKey(now)))?.count ?? 0;
}

export async function countNewPull(now: Date): Promise<void> {
  await writeJSON(dayKey(now), { count: (await newPullsToday(now)) + 1 });
}
