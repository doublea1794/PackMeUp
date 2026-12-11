import Anthropic from "@anthropic-ai/sdk";
import { betaZodOutputFormat } from "@anthropic-ai/sdk/helpers/beta/zod";
import type { Airline } from "./airlines.js";
import { Extraction } from "./policy.js";

const client = new Anthropic(); // ANTHROPIC_API_KEY from the environment

/** Set CLAUDE_MODEL to change it. Reading one page is a small job, so effort stays low. */
const model = process.env.CLAUDE_MODEL ?? "claude-opus-5-5";

const system = `You read an airline's own baggage policy and report what its standard economy fare includes.

Report, for the airline's standard (main cabin) economy fare on a domestic or short-haul flight:
- includedPersonalItems: personal items (under the seat) included at no charge
- includedCarryOns: full-size carry-on bags (overhead bin) included at no charge
- includedCheckedBags: checked bags included at no charge

Rules:
- Use only what the airline's page says. Never use what you remember about the airline.
- Ignore basic economy, premium cabins, elite status, credit card benefits and military exemptions,
  unless the airline has only one economy fare.
- If the airline sells bags only as add-ons to a bare fare, report that bare fare.
- fare: name the fare and route the counts apply to, in the page's words, in a few words.
- sourceQuote: copy one sentence from the page, word for word, that states the checked bag allowance or fee.
- sourceUrl: the address of the page the counts came from.
- If the page doesn't state these allowances, set found to false and the counts to 0.`;

export interface ExtractionResult {
  extraction: Extraction;
  /** The text the quote can be checked against, when there is one. */
  pageText: string | null;
}

/** Reads a page we already downloaded: the cheapest path, one short request with no tools. */
export async function extractFromText(airline: Airline, url: string, pageText: string): Promise<ExtractionResult> {
  const response = await client.beta.messages.parse({
    model,
    max_tokens: 4000,
    betas: ["server-side-fallback-2026-07-01"],
    fallbacks: "default",
    output_config: { effort: "low", format: betaZodOutputFormat(Extraction) },
    system,
    messages: [{
      role: "user",
      content: `Airline: ${airline.name} (${airline.code})\nPage: ${url}\n\n<page>\n${pageText}\n</page>`,
    }],
  });
  logUsage(airline, "inline", response.usage);
  if (response.stop_reason === "refusal" || !response.parsed_output) {
    throw new Error(`No answer for ${airline.code} (${response.stop_reason})`);
  }
  return { extraction: response.parsed_output, pageText };
}

/**
 * Lets Claude fetch the page itself, for sites that refuse our download, and for a new airline
 * with no known page, finds it with a search. Both tools only reach the airline's own domain.
 */
export async function extractWithWeb(airline: Airline, url: string | undefined): Promise<ExtractionResult> {
  const tools: Anthropic.Beta.BetaToolUnion[] = [
    { type: "web_fetch_20260318", name: "web_fetch", max_uses: 3, allowed_domains: [airline.domain] },
  ];
  if (!url) {
    tools.push({ type: "web_search_20260318", name: "web_search", max_uses: 3, allowed_domains: [airline.domain] });
  }
  const ask = url
    ? `Read ${airline.name}'s baggage page and report its allowances: ${url}`
    : `Find ${airline.name}'s (${airline.code}) official baggage policy page on ${airline.domain} and report its allowances.`;
  const messages: Anthropic.Beta.BetaMessageParam[] = [{ role: "user", content: ask }];

  let container: string | undefined;
  for (let attempt = 0; attempt < 4; attempt++) {
    const response = await client.beta.messages.parse({
      model,
      max_tokens: 8000,
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
      output_config: { effort: "low", format: betaZodOutputFormat(Extraction) },
      system,
      tools,
      messages,
      ...(container ? { container } : {}),
    });
    logUsage(airline, url ? "web fetch" : "web search", response.usage);
    container = response.container?.id ?? container;

    if (response.stop_reason === "pause_turn") {
      // A long server-tool turn: send it back unchanged and the server carries on.
      messages.push({ role: "assistant", content: response.content });
      continue;
    }
    if (response.stop_reason === "refusal" || !response.parsed_output) {
      throw new Error(`No answer for ${airline.code} (${response.stop_reason})`);
    }
    const fetched = fetchedText(response.content);
    return { extraction: response.parsed_output, pageText: fetched.length > 0 ? fetched : null };
  }
  throw new Error(`${airline.code}: still paused after 4 resumes`);
}

/**
 * Every string inside the server tools' results (web fetch, and the code that filters fetched pages),
 * to check the quote against what was actually read.
 */
function fetchedText(content: Anthropic.Beta.BetaContentBlock[]): string {
  const strings: string[] = [];
  const collect = (value: unknown): void => {
    if (typeof value === "string") strings.push(value);
    else if (Array.isArray(value)) value.forEach(collect);
    else if (value && typeof value === "object") Object.values(value).forEach(collect);
  };
  for (const block of content) {
    if (block.type.endsWith("_tool_result") && "content" in block) collect(block.content);
  }
  return strings.join("\n");
}

function logUsage(airline: Airline, how: string, usage: Anthropic.Beta.BetaUsage): void {
  console.log(JSON.stringify({
    event: "airline_policy_ai_call",
    airline: airline.code,
    how,
    input_tokens: usage.input_tokens,
    output_tokens: usage.output_tokens,
  }));
}
