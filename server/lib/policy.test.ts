import { test } from "node:test";
import assert from "node:assert/strict";
import { htmlToText, comparable } from "./page.js";
import { dueForCheck, isOnDomain, rejectionReason, type Extraction, type StoredPolicy } from "./policy.js";

const page = "Checked bags\nThe first checked bag is $35 on flights within the U.S.\nCarry-on bags are free.";

const good: Extraction = {
  found: true,
  fare: "Main Cabin, US domestic",
  includedPersonalItems: 1,
  includedCarryOns: 1,
  includedCheckedBags: 0,
  sourceQuote: "The first checked bag is $35 on flights within the U.S.",
  sourceUrl: "https://www.delta.com/us/en/baggage/overview",
};

test("a good extraction passes", () => {
  assert.equal(rejectionReason(good, page, "delta.com"), null);
});

test("a quote that isn't on the page is rejected", () => {
  assert.equal(rejectionReason({ ...good, sourceQuote: "The first checked bag is free on all flights." }, page, "delta.com"),
    "the quote isn't on the page");
});

test("the quote check ignores case, curly quotes and line breaks", () => {
  const curly = "Carry’s rule:\nthe FIRST checked bag is $35";
  assert.equal(comparable(curly), "carry's rule: the first checked bag is $35");
  assert.equal(rejectionReason({ ...good, sourceQuote: "the FIRST checked\n bag is $35 on flights within the U.S." }, page, "delta.com"), null);
});

test("without page text the quote can't be checked, so it's accepted", () => {
  assert.equal(rejectionReason(good, null, "delta.com"), null);
});

test("not found, odd counts and other sites are rejected", () => {
  assert.equal(rejectionReason({ ...good, found: false }, page, "delta.com"), "the page doesn't state the allowance");
  assert.equal(rejectionReason({ ...good, includedCheckedBags: 7 }, page, "delta.com"), "a count is out of range");
  assert.equal(rejectionReason({ ...good, includedCarryOns: -1 }, page, "delta.com"), "a count is out of range");
  assert.equal(rejectionReason({ ...good, sourceUrl: "https://bagfees.example.com/delta" }, page, "delta.com"),
    "the source isn't the airline's own site");
});

test("subdomains count as the airline's site, look-alikes don't", () => {
  assert.equal(isOnDomain("https://www.delta.com/x", "delta.com"), true);
  assert.equal(isOnDomain("https://delta.com", "delta.com"), true);
  assert.equal(isOnDomain("https://notdelta.com/x", "delta.com"), false);
  assert.equal(isOnDomain("https://delta.com.evil.example/x", "delta.com"), false);
  assert.equal(isOnDomain("not a url", "delta.com"), false);
});

test("html becomes its visible text", () => {
  const html = `<html><head><style>p{}</style><script>var x = "<p>no</p>";</script></head>
    <body><h1>Bags</h1><p>First bag:&nbsp;$35 &amp; up</p><!-- hidden --></body></html>`;
  assert.equal(htmlToText(html), "Bags\nFirst bag: $35 & up");
});

function stored(code: string, daysAgo: number, now: Date): StoredPolicy {
  const at = new Date(now.getTime() - daysAgo * 86_400_000).toISOString();
  return { code, name: code, fare: "", includedPersonalItems: 1, includedCarryOns: 1, includedCheckedBags: 0,
           sourceUrl: "", sourceQuote: "", checkedAt: at, changedAt: at };
}

test("only week-old policies are due, oldest first, up to the limit", () => {
  const now = new Date("2026-12-11T09:00:00Z");
  const policies = [stored("AA", 3, now), stored("DL", 9, now), stored("UA", 7, now), stored("WN", 14, now)];
  assert.deepEqual(dueForCheck(policies, now, 10).map((p) => p.code), ["WN", "DL", "UA"]);
  assert.deepEqual(dueForCheck(policies, now, 2).map((p) => p.code), ["WN", "DL"]);
});
