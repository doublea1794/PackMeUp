import type { Airline } from "./airlines.js";
import { extractFromText, extractWithWeb, type ExtractionResult } from "./extract.js";
import { fetchPageText, type FetchedPage } from "./page.js";
import { isOnDomain, rejectionReason, sameCounts, type StoredPolicy } from "./policy.js";

export interface CheckResult {
  policy: StoredPolicy;
  /** False when the page hadn't changed, so no AI call was made. */
  usedAI: boolean;
}

/**
 * Reads an airline's baggage page and returns its current policy. Throws when the page can't be
 * read or the answer fails the checks in `rejectionReason`; the caller then keeps the last good one.
 *
 * Cheapest first: download the page ourselves and, when its text hasn't changed since last time,
 * make no AI call at all. A changed page is sent inline in one request. Only sites that refuse
 * our download, and new airlines with no known page, use Claude's web fetch or search.
 */
export async function checkAirline(airline: Airline, existing: StoredPolicy | null, now: Date): Promise<CheckResult> {
  const url = existing?.sourceUrl ?? airline.policyUrl;
  let page: FetchedPage | null = url ? await fetchPageText(url) : null;

  if (existing && page && page.hash === existing.pageHash) {
    return { policy: { ...existing, checkedAt: now.toISOString() }, usedAI: false };
  }

  let result: ExtractionResult;
  if (url && page) {
    result = await extractFromText(airline, url, page.text);
  } else {
    result = await extractWithWeb(airline, url);
  }

  const reason = rejectionReason(result.extraction, result.pageText, airline.domain);
  if (reason) throw new Error(`${airline.code}: ${reason}`);

  const { extraction } = result;
  const sourceUrl = isOnDomain(extraction.sourceUrl, airline.domain) ? extraction.sourceUrl : url!;
  // A page found by search: download it now (free), so next week's check can skip the AI if it's unchanged.
  if (!page || sourceUrl !== url) page = await fetchPageText(sourceUrl);

  const counts = {
    includedPersonalItems: extraction.includedPersonalItems,
    includedCarryOns: extraction.includedCarryOns,
    includedCheckedBags: extraction.includedCheckedBags,
  };
  return {
    policy: {
      code: airline.code,
      name: airline.name,
      fare: extraction.fare.trim(),
      ...counts,
      sourceUrl,
      sourceQuote: extraction.sourceQuote.trim(),
      checkedAt: now.toISOString(),
      changedAt: existing && sameCounts(existing, counts) ? existing.changedAt : now.toISOString(),
      ...(page ? { pageHash: page.hash } : {}),
    },
    usedAI: true,
  };
}
