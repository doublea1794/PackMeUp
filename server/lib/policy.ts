import { z } from "zod";
import { comparable } from "./page.js";

/** What Claude reports from an airline's baggage page. */
export const Extraction = z.object({
  /** False when the page doesn't say how many bags the fare includes. */
  found: z.boolean(),
  /** The fare and route the counts are for, as the page names them ("Main Cabin, US domestic"). */
  fare: z.string(),
  includedPersonalItems: z.number().int(),
  includedCarryOns: z.number().int(),
  includedCheckedBags: z.number().int(),
  /** A sentence copied word for word from the page that states the checked bag allowance. */
  sourceQuote: z.string(),
  /** The page the counts came from. */
  sourceUrl: z.string(),
});
export type Extraction = z.infer<typeof Extraction>;

/** One airline's policy as stored and served to the app. */
export interface StoredPolicy {
  code: string;
  name: string;
  fare: string;
  includedPersonalItems: number;
  includedCarryOns: number;
  includedCheckedBags: number;
  sourceUrl: string;
  sourceQuote: string;
  /** When the page was last read (ISO 8601), changed or not. */
  checkedAt: string;
  /** When the counts last changed. */
  changedAt: string;
  /** Hash of the page text we downloaded, to skip the AI when the page hasn't changed. */
  pageHash?: string;
}

/** What the app gets: the stored policy without server bookkeeping. */
export type PublicPolicy = Omit<StoredPolicy, "pageHash">;

export function toPublic({ pageHash: _hash, ...policy }: StoredPolicy): PublicPolicy {
  return policy;
}

const maxCount = 3;

/**
 * Accepts an extraction only when it found a policy, every count is 0–3, and its quote really is
 * on the page (when we have the page's text). Anything else keeps the last good policy.
 * Returns the reason it was rejected, or null when it's good.
 */
export function rejectionReason(extraction: Extraction, pageText: string | null, domain: string): string | null {
  if (!extraction.found) return "the page doesn't state the allowance";
  const counts = [extraction.includedPersonalItems, extraction.includedCarryOns, extraction.includedCheckedBags];
  if (counts.some((count) => count < 0 || count > maxCount)) return "a count is out of range";
  if (extraction.fare.trim().length === 0) return "no fare named";
  const quote = comparable(extraction.sourceQuote);
  if (quote.length < 10 || quote.length > 500) return "no usable quote";
  if (pageText !== null && !comparable(pageText).includes(quote)) return "the quote isn't on the page";
  if (!isOnDomain(extraction.sourceUrl, domain)) return "the source isn't the airline's own site";
  return null;
}

export function isOnDomain(url: string, domain: string): boolean {
  try {
    const host = new URL(url).hostname.toLowerCase();
    return host === domain || host.endsWith(`.${domain}`);
  } catch {
    return false;
  }
}

export function sameCounts(a: Pick<StoredPolicy, "includedPersonalItems" | "includedCarryOns" | "includedCheckedBags">,
                           b: Pick<StoredPolicy, "includedPersonalItems" | "includedCarryOns" | "includedCheckedBags">): boolean {
  return a.includedPersonalItems === b.includedPersonalItems
    && a.includedCarryOns === b.includedCarryOns
    && a.includedCheckedBags === b.includedCheckedBags;
}

export const weekMs = 7 * 24 * 60 * 60 * 1000;

/** Policies due for their weekly check, oldest first, at most `limit`. */
export function dueForCheck(policies: StoredPolicy[], now: Date, limit: number): StoredPolicy[] {
  return policies
    .filter((policy) => now.getTime() - Date.parse(policy.checkedAt) >= weekMs)
    .sort((a, b) => Date.parse(a.checkedAt) - Date.parse(b.checkedAt))
    .slice(0, limit);
}
