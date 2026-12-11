import { createHash } from "node:crypto";

/** Visible text of an HTML page: scripts, styles and tags removed, entities decoded, spaces collapsed. */
export function htmlToText(html: string): string {
  return normalizeSpaces(
    html
      .replace(/<(script|style|noscript|svg|template)\b[\s\S]*?<\/\1>/gi, " ")
      .replace(/<!--[\s\S]*?-->/g, " ")
      .replace(/<(br|p|div|li|tr|h[1-6]|section|article)\b[^>]*>/gi, "\n")
      .replace(/<[^>]+>/g, " ")
      .replace(/&nbsp;/gi, " ")
      .replace(/&lt;/gi, "<")
      .replace(/&gt;/gi, ">")
      .replace(/&quot;/gi, '"')
      .replace(/&#39;|&apos;|&rsquo;|&lsquo;/gi, "'")
      .replace(/&#(\d+);/g, (_, n: string) => String.fromCodePoint(Number(n)))
      .replace(/&amp;/gi, "&"),
  );
}

export function normalizeSpaces(text: string): string {
  return text
    .replace(/[ \t\r\f\v ]+/g, " ")
    .replace(/ *\n[\s]*/g, "\n")
    .trim();
}

/** For comparing a quote with a page: lowercase, curly quotes straightened, all whitespace one space. */
export function comparable(text: string): string {
  return text
    .toLowerCase()
    .replace(/[‘’]/g, "'")
    .replace(/[“”]/g, '"')
    .replace(/\s+/g, " ")
    .trim();
}

export function sha256(text: string): string {
  return createHash("sha256").update(text).digest("hex");
}

/** Pages longer than this go to Claude's own web fetch instead of being sent inline. */
export const maxInlineChars = 150_000;

export interface FetchedPage {
  text: string;
  hash: string;
}

/**
 * Downloads a page ourselves, which costs no AI. Null when the site refuses (many airline sites
 * block servers), or the page is too short to hold a policy or too long to send inline.
 */
export async function fetchPageText(url: string): Promise<FetchedPage | null> {
  try {
    const response = await fetch(url, {
      headers: { "user-agent": "ForgetNothingBagPolicyCheck/1.0", accept: "text/html" },
      redirect: "follow",
      signal: AbortSignal.timeout(15_000),
    });
    if (!response.ok) return null;
    const text = htmlToText(await response.text());
    if (text.length < 500 || text.length > maxInlineChars) return null;
    return { text, hash: sha256(text) };
  } catch {
    return null;
  }
}
